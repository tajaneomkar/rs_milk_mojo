import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'config/service_locator.dart';
import 'core/l10n/l10n.dart';
import 'core/theme/app_theme.dart';
import 'domain/repositories/auth_repository.dart';
import 'presentation/screens/auth/farm_setup_screen.dart';
import 'presentation/screens/auth/login_screen.dart';
import 'presentation/screens/auth/splash_screen.dart';
import 'presentation/shell/app_shell.dart';
import 'state/farm_cubit.dart';
import 'state/session_cubit.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  Object? startupError;
  try {
    await configureDependencies();
  } catch (e) {
    // Firebase is configured but could not start. Do NOT fall back to device
    // storage: show a clear message instead.
    startupError = e;
    debugPrint('Startup error: $e');
  }
  runApp(
    startupError == null ? const RsMilkMojoApp() : const _StartupFailedApp(),
  );
}

class RsMilkMojoApp extends StatelessWidget {
  const RsMilkMojoApp({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => SessionCubit(
        auth: sl<AuthRepository>(),
        prefs: sl<SharedPreferences>(),
        dataSourceFactory: sl<FarmDataSourceFactory>(),
      )..start(),
      child: BlocBuilder<SessionCubit, SessionState>(
        buildWhen: (a, b) => a.language != b.language || a.status != b.status,
        builder: (context, state) {
          return MaterialApp(
            key: ValueKey(
              state.status == SessionStatus.ready
                  ? state.user?.uid
                  : state.status,
            ),
            title: 'RS Milk Mojo',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.build(state.language),
            locale: Locale(state.language),
            supportedLocales: L10n.supportedLocales,
            localizationsDelegates: const [
              L10n.delegate,
              GlobalMaterialLocalizations.delegate,
              GlobalWidgetsLocalizations.delegate,
              GlobalCupertinoLocalizations.delegate,
            ],
            builder: (context, child) {
              if (state.status != SessionStatus.ready) return child!;
              return BlocProvider(
                create: (_) =>
                    FarmCubit(context.read<SessionCubit>().repository),
                child: child,
              );
            },
            home: const _Root(),
          );
        },
      ),
    );
  }
}

class _Root extends StatelessWidget {
  const _Root();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<SessionCubit, SessionState>(
      buildWhen: (a, b) => a.status != b.status || a.user != b.user,
      builder: (context, state) {
        switch (state.status) {
          case SessionStatus.starting:
            return const SplashScreen();
          case SessionStatus.error:
            return SplashScreen(
              onRetry: () => context.read<SessionCubit>().start(),
            );
          case SessionStatus.signedOut:
            return const LoginScreen();
          case SessionStatus.needsSetup:
            return const FarmSetupScreen();
          case SessionStatus.ready:
            return const AppShell();
        }
      },
    );
  }
}

class _StartupFailedApp extends StatelessWidget {
  const _StartupFailedApp();

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: AppTheme.build('mr'),
      locale: const Locale('mr'),
      supportedLocales: L10n.supportedLocales,
      localizationsDelegates: const [
        L10n.delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      home: const SplashScreen(fatal: true),
    );
  }
}
