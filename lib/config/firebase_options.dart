import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

/// Firebase configuration, read from `--dart-define` values so no project
/// credentials are kept in source code. See FIREBASE_SETUP.md.
///
/// When nothing is configured the app runs in device-only development mode.
/// When Firebase IS configured and fails to start, the app shows an error
/// instead of silently falling back to device storage.
class DefaultFirebaseOptions {
  static const String apiKey = String.fromEnvironment('FIREBASE_API_KEY');
  static const String appId = String.fromEnvironment('FIREBASE_APP_ID');
  static const String messagingSenderId = String.fromEnvironment(
    'FIREBASE_MESSAGING_SENDER_ID',
  );
  static const String projectId = String.fromEnvironment('FIREBASE_PROJECT_ID');
  static const String storageBucket = String.fromEnvironment(
    'FIREBASE_STORAGE_BUCKET',
  );
  static const String authDomain = String.fromEnvironment(
    'FIREBASE_AUTH_DOMAIN',
  );
  static const String iosBundleId = String.fromEnvironment(
    'FIREBASE_IOS_BUNDLE_ID',
  );
  static const bool useEmulator = bool.fromEnvironment(
    'USE_FIREBASE_EMULATOR',
    defaultValue: false,
  );

  static bool get isConfigured =>
      (apiKey.isNotEmpty && appId.isNotEmpty && projectId.isNotEmpty) ||
      useEmulator;

  /// Cow photos need Firebase Storage. An empty bucket means it is not set up.
  static bool get photosEnabled =>
      !isConfigured || useEmulator || storageBucket.isNotEmpty;

  static FirebaseOptions get currentPlatform {
    final pid = projectId.isNotEmpty ? projectId : 'demo-rs-milk-mojo';
    return FirebaseOptions(
      apiKey: apiKey.isNotEmpty ? apiKey : 'emulator-api-key',
      appId: appId.isNotEmpty ? appId : '1:000000000000:web:0000000000000000',
      messagingSenderId: messagingSenderId.isNotEmpty
          ? messagingSenderId
          : '000000000000',
      projectId: pid,
      authDomain: authDomain.isNotEmpty ? authDomain : '$pid.firebaseapp.com',
      storageBucket: storageBucket.isNotEmpty
          ? storageBucket
          : '$pid.firebasestorage.app',
      iosBundleId: iosBundleId.isNotEmpty ? iosBundleId : null,
    );
  }

  static String get emulatorHost =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : 'localhost';
}
