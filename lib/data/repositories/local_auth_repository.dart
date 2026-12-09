import 'dart:async';
import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../core/errors/exceptions.dart';
import '../../domain/models/user_account.dart';
import '../../domain/repositories/auth_repository.dart';

class _StoredUser {
  _StoredUser({
    required this.account,
    required this.password,
  });

  final UserAccount account;
  final String password;

  Map<String, dynamic> toJson() => {
        'account': account.toJson(),
        'password': password,
      };

  factory _StoredUser.fromJson(Map<String, dynamic> json) => _StoredUser(
        account: UserAccount.fromJson(
          Map<String, dynamic>.from(json['account'] as Map),
        ),
        password: (json['password'] as String?) ?? '',
      );
}

/// Local/offline-capable AuthRepository used in Demo mode, local development, and automated tests.
class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository({this.prefs});

  final SharedPreferences? prefs;
  static const _usersKey = 'dl_local_auth_users_v1';
  static const _currentKey = 'dl_local_auth_current_v1';

  final _controller = StreamController<UserAccount?>.broadcast();
  final Map<String, _StoredUser> _users = {};
  UserAccount? _currentUser;
  bool _loaded = false;

  void _ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    final p = prefs;
    if (p == null) return;
    final rawUsers = p.getString(_usersKey);
    if (rawUsers != null) {
      final list = jsonDecode(rawUsers) as List;
      for (final item in list) {
        final su = _StoredUser.fromJson(Map<String, dynamic>.from(item as Map));
        _users[su.account.email.toLowerCase()] = su;
      }
    }
    final rawCurrent = p.getString(_currentKey);
    if (rawCurrent != null) {
      _currentUser = UserAccount.fromJson(
        Map<String, dynamic>.from(jsonDecode(rawCurrent) as Map),
      );
    }
  }

  Future<void> _persist() async {
    final p = prefs;
    if (p == null) return;
    await p.setString(
      _usersKey,
      jsonEncode(_users.values.map((u) => u.toJson()).toList()),
    );
    if (_currentUser != null) {
      await p.setString(_currentKey, jsonEncode(_currentUser!.toJson()));
    } else {
      await p.remove(_currentKey);
    }
  }

  @override
  UserAccount? get currentUser {
    _ensureLoaded();
    return _currentUser;
  }

  @override
  Stream<UserAccount?> authStateChanges() async* {
    _ensureLoaded();
    yield _currentUser;
    yield* _controller.stream;
  }

  @override
  Future<UserAccount> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    _ensureLoaded();
    final key = email.trim().toLowerCase();
    if (key.isEmpty || !key.contains('@')) {
      throw AuthException('Please enter a valid email address.');
    }
    if (password.length < 6) {
      throw AuthException('Password must be at least 6 characters.');
    }
    if (_users.containsKey(key)) {
      throw AuthException('An account with this email already exists.');
    }
    final user = UserAccount(
      uid: 'uid_${const Uuid().v4().substring(0, 8)}',
      email: key,
      displayName: displayName.trim().isEmpty ? key.split('@').first : displayName.trim(),
      emailVerified: false,
    );
    _users[key] = _StoredUser(account: user, password: password);
    _currentUser = user;
    await _persist();
    _controller.add(_currentUser);
    return user;
  }

  @override
  Future<UserAccount> signIn({
    required String email,
    required String password,
  }) async {
    _ensureLoaded();
    final key = email.trim().toLowerCase();
    final stored = _users[key];
    if (stored == null || stored.password != password) {
      throw AuthException('Invalid email or password.');
    }
    _currentUser = stored.account;
    await _persist();
    _controller.add(_currentUser);
    return stored.account;
  }

  @override
  Future<UserAccount> enterDemoAccount() async {
    _ensureLoaded();
    const demoUser = UserAccount(
      uid: 'demo_owner_uid',
      email: 'owner@dairyledger.demo',
      displayName: 'Rajesh Patil (Demo)',
      emailVerified: true,
      isDemo: true,
    );
    _currentUser = demoUser;
    await _persist();
    _controller.add(_currentUser);
    return demoUser;
  }

  @override
  Future<void> sendEmailVerification() async {
    _ensureLoaded();
    final cur = _currentUser;
    if (cur == null) return;
    // In local/test mode, verification marks the local test user verified upon check.
    final verified = cur.copyWith(emailVerified: true);
    final stored = _users[cur.email.toLowerCase()];
    if (stored != null) {
      _users[cur.email.toLowerCase()] =
          _StoredUser(account: verified, password: stored.password);
    }
    _currentUser = verified;
    await _persist();
  }

  @override
  Future<UserAccount?> reloadUser() async {
    _ensureLoaded();
    _controller.add(_currentUser);
    return _currentUser;
  }

  @override
  Future<void> sendPasswordResetEmail(String email) async {
    _ensureLoaded();
    final key = email.trim().toLowerCase();
    if (key.isEmpty || !key.contains('@')) {
      throw AuthException('Enter a valid email address to reset your password.');
    }
  }

  @override
  Future<void> signOut() async {
    _ensureLoaded();
    _currentUser = null;
    await _persist();
    _controller.add(null);
  }

  /// Test helper: add or switch to a stored user directly (e.g. staff member).
  Future<void> seedUser(UserAccount account, {String password = 'password123'}) async {
    _ensureLoaded();
    _users[account.email.toLowerCase()] =
        _StoredUser(account: account, password: password);
    await _persist();
  }
}
