import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/app_user.dart';
import '../../domain/repositories/auth_repository.dart';

/// Device-only accounts for development without Firebase.
///
/// Uses the same storage keys as the earlier app version so existing local
/// accounts keep working. Passwords are stored as salted SHA-256 hashes;
/// legacy plain passwords are upgraded on the next successful sign in.
class LocalAuthRepository implements AuthRepository {
  LocalAuthRepository(this.prefs);

  final SharedPreferences prefs;
  static const _usersKey = 'dl_local_auth_users_v1';
  static const _currentKey = 'dl_local_auth_current_v1';

  AppUser? _current;

  List<Map<String, dynamic>> _users() {
    final raw = prefs.getString(_usersKey);
    if (raw == null) return [];
    return (jsonDecode(raw) as List)
        .map((e) => Map<String, dynamic>.from(e as Map))
        .toList();
  }

  Future<void> _saveUsers(List<Map<String, dynamic>> users) =>
      prefs.setString(_usersKey, jsonEncode(users));

  static String _hash(String salt, String password) =>
      sha256.convert(utf8.encode('$salt:$password')).toString();

  static AppUser _fromAccount(Map<String, dynamic> a) => AppUser(
    uid: a['uid'] as String,
    email: a['email'] as String,
    name: (a['displayName'] as String?) ?? '',
  );

  Future<void> _setCurrent(Map<String, dynamic>? account) async {
    if (account == null) {
      _current = null;
      await prefs.remove(_currentKey);
    } else {
      _current = _fromAccount(account);
      await prefs.setString(_currentKey, jsonEncode(account));
    }
  }

  @override
  AppUser? get currentUser => _current;

  @override
  Future<AppUser?> restoreSession() async {
    final raw = prefs.getString(_currentKey);
    if (raw == null) return null;
    final account = Map<String, dynamic>.from(jsonDecode(raw) as Map);
    if (account['isDemo'] == true) {
      await _setCurrent(null); // demo accounts are no longer offered
      return null;
    }
    _current = _fromAccount(account);
    return _current;
  }

  @override
  Future<AppUser> signIn({
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    final users = _users();
    final i = users.indexWhere(
      (u) => (Map<String, dynamic>.from(u['account'] as Map))['email'] == key,
    );
    if (i < 0) throw const AppException('err_login_failed');
    final stored = users[i];
    final salt = stored['salt'] as String?;
    final ok = salt != null
        ? stored['passwordHash'] == _hash(salt, password)
        : stored['password'] == password;
    if (!ok) throw const AppException('err_login_failed');
    if (salt == null) {
      final newSalt = const Uuid().v4();
      stored
        ..remove('password')
        ..['salt'] = newSalt
        ..['passwordHash'] = _hash(newSalt, password);
      users[i] = stored;
      await _saveUsers(users);
    }
    final account = Map<String, dynamic>.from(stored['account'] as Map);
    await _setCurrent(account);
    return _current!;
  }

  @override
  Future<AppUser> signUp({
    required String name,
    required String email,
    required String password,
  }) async {
    final key = email.trim().toLowerCase();
    if (!key.contains('@') || !key.contains('.')) {
      throw const AppException('err_email_invalid');
    }
    if (password.length < 6) throw const AppException('err_password_short');
    final users = _users();
    final exists = users.any(
      (u) => (Map<String, dynamic>.from(u['account'] as Map))['email'] == key,
    );
    if (exists) throw const AppException('err_email_in_use');
    final salt = const Uuid().v4();
    final account = {
      'uid': 'uid_${const Uuid().v4().replaceAll('-', '').substring(0, 12)}',
      'email': key,
      'displayName': name.trim(),
      'emailVerified': true,
      'isDemo': false,
    };
    users.add({
      'account': account,
      'salt': salt,
      'passwordHash': _hash(salt, password),
    });
    await _saveUsers(users);
    await _setCurrent(account);
    return _current!;
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    // There is no email server in device-only mode.
    throw const AppException('err_reset_local');
  }

  @override
  Future<void> signOut() => _setCurrent(null);
}
