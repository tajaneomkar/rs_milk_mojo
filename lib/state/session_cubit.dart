import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/service_locator.dart';
import '../core/errors/app_exception.dart';
import '../data/farm_repository.dart';
import '../data/local/legacy_import.dart';
import '../domain/models/app_user.dart';
import '../domain/models/farm.dart';
import '../domain/repositories/auth_repository.dart';

enum SessionStatus { starting, error, signedOut, needsSetup, ready }

class SessionState extends Equatable {
  const SessionState({
    this.status = SessionStatus.starting,
    this.user,
    this.farm,
    this.language = 'mr',
  });

  final SessionStatus status;
  final AppUser? user;
  final Farm? farm;
  final String language;

  SessionState copyWith({
    SessionStatus? status,
    AppUser? user,
    Farm? farm,
    String? language,
  }) => SessionState(
    status: status ?? this.status,
    user: user ?? this.user,
    farm: farm ?? this.farm,
    language: language ?? this.language,
  );

  @override
  List<Object?> get props => [status, user, farm, language];
}

/// Login, farm setup and app language.
class SessionCubit extends Cubit<SessionState> {
  SessionCubit({
    required this.auth,
    required this.prefs,
    required this.dataSourceFactory,
  }) : super(SessionState(language: prefs.getString(_langKey) ?? 'mr'));

  static const _langKey = 'rsm.language';

  final AuthRepository auth;
  final SharedPreferences prefs;
  final FarmDataSourceFactory dataSourceFactory;

  FarmRepository? _repo;

  /// The signed-in farmer's data. Only valid when status is ready.
  FarmRepository get repository => _repo!;

  Future<void> start() async {
    emit(state.copyWith(status: SessionStatus.starting));
    try {
      final user = await auth.restoreSession();
      if (user == null) {
        emit(
          SessionState(
            status: SessionStatus.signedOut,
            language: state.language,
          ),
        );
        return;
      }
      await _open(user);
    } catch (e, s) {
      debugPrint('Startup failed: $e\n$s');
      emit(state.copyWith(status: SessionStatus.error));
    }
  }

  Future<void> _open(AppUser user) async {
    final source = dataSourceFactory(user.uid);
    if (source.isLocalOnly) {
      await LegacyImport.run(prefs, user.uid, source);
    }
    final repo = FarmRepository(source);
    await repo.loadBasics();
    _repo = repo;
    final farm = repo.farm;
    if (farm == null) {
      emit(
        SessionState(
          status: SessionStatus.needsSetup,
          user: user,
          language: state.language,
        ),
      );
    } else {
      await prefs.setString(_langKey, farm.language);
      emit(
        SessionState(
          status: SessionStatus.ready,
          user: user,
          farm: farm,
          language: farm.language,
        ),
      );
    }
  }

  /// Throws [AppException] with a translation key on failure.
  Future<void> signIn(String email, String password) async {
    final user = await auth.signIn(email: email, password: password);
    await _openOrSignOut(user);
  }

  Future<void> signUp(String name, String email, String password) async {
    final user = await auth.signUp(
      name: name,
      email: email,
      password: password,
    );
    await _openOrSignOut(user);
  }

  Future<void> _openOrSignOut(AppUser user) async {
    try {
      await _open(user);
    } on AppException {
      await auth.signOut();
      rethrow;
    } catch (e) {
      await auth.signOut();
      throw AppException('err_load', detail: '$e');
    }
  }

  Future<void> sendPasswordReset(String email) => auth.sendPasswordReset(email);

  Future<void> completeSetup(Farm farm) async {
    final saved = await repository.saveFarm(farm);
    await prefs.setString(_langKey, saved.language);
    emit(
      state.copyWith(
        status: SessionStatus.ready,
        farm: saved,
        language: saved.language,
      ),
    );
  }

  Future<void> updateFarm(Farm farm) async {
    final saved = await repository.saveFarm(farm);
    await prefs.setString(_langKey, saved.language);
    emit(state.copyWith(farm: saved, language: saved.language));
  }

  /// Changes the language immediately; saved to the farm profile when signed in.
  Future<void> setLanguage(String code) async {
    await prefs.setString(_langKey, code);
    final farm = state.farm;
    if (farm != null && _repo != null) {
      emit(
        state.copyWith(
          language: code,
          farm: farm.copyWith(language: code),
        ),
      );
      await repository.saveFarm(farm.copyWith(language: code));
    } else {
      emit(state.copyWith(language: code));
    }
  }

  Future<void> signOut() async {
    await auth.signOut();
    _repo = null;
    emit(
      SessionState(status: SessionStatus.signedOut, language: state.language),
    );
  }
}
