import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase configuration loader.
///
/// Private project credentials are NOT hardcoded in source control.
/// Configure by running `flutterfire configure` (which replaces this file),
/// or by passing `--dart-define=FIREBASE_API_KEY=...`, `FIREBASE_APP_ID=...`,
/// `FIREBASE_MESSAGING_SENDER_ID=...`, `FIREBASE_PROJECT_ID=...`,
/// `FIREBASE_STORAGE_BUCKET=...`, `FIREBASE_AUTH_DOMAIN=...`,
/// or `USE_FIREBASE_EMULATOR=true`.
class DefaultFirebaseOptions {
  static const String apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String messagingSenderId =
      String.fromEnvironment('FIREBASE_MESSAGING_SENDER_ID');
  static const String projectId =
      String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String storageBucket =
      String.fromEnvironment('FIREBASE_STORAGE_BUCKET');
  static const String authDomain =
      String.fromEnvironment('FIREBASE_AUTH_DOMAIN');
  static const bool useEmulator =
      bool.fromEnvironment('USE_FIREBASE_EMULATOR', defaultValue: false);

  static bool get isConfigured =>
      (apiKey.isNotEmpty && appId.isNotEmpty && projectId.isNotEmpty) ||
      useEmulator;

  static FirebaseOptions get currentPlatform {
    final pid = projectId.isNotEmpty ? projectId : 'dairy-ledger-local';
    return FirebaseOptions(
      apiKey: apiKey.isNotEmpty ? apiKey : 'demo-emulator-api-key',
      appId: appId.isNotEmpty ? appId : '1:000000000000:web:dairyledger',
      messagingSenderId:
          messagingSenderId.isNotEmpty ? messagingSenderId : '000000000000',
      projectId: pid,
      authDomain: authDomain.isNotEmpty ? authDomain : '$pid.firebaseapp.com',
      storageBucket:
          storageBucket.isNotEmpty ? storageBucket : '$pid.firebasestorage.app',
    );
  }

  static String get emulatorHost =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
          ? '10.0.2.2'
          : 'localhost';
}
