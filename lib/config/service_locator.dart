import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../data/firebase/firebase_auth_repository.dart';
import '../data/firebase/firestore_farm_data_source.dart';
import '../data/local/local_auth_repository.dart';
import '../data/local/local_farm_data_source.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/farm_data_source.dart';
import 'firebase_options.dart';

final sl = GetIt.instance;

typedef FarmDataSourceFactory = FarmDataSource Function(String uid);

/// Chooses Firebase (when configured) or device-only storage.
///
/// Throws when Firebase is configured but cannot start, so production data is
/// never silently written to the device instead of the cloud.
Future<void> configureDependencies() async {
  await sl.reset();
  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(prefs);

  if (DefaultFirebaseOptions.isConfigured) {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );
    final db = FirebaseFirestore.instance;
    db.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );
    if (DefaultFirebaseOptions.useEmulator) {
      final host = DefaultFirebaseOptions.emulatorHost;
      await FirebaseAuth.instance.useAuthEmulator(host, 9099);
      db.useFirestoreEmulator(host, 8080);
      await FirebaseStorage.instance.useStorageEmulator(host, 9199);
    }
    sl.registerSingleton<AuthRepository>(
      FirebaseAuthRepository(FirebaseAuth.instance),
    );
    sl.registerSingleton<FarmDataSourceFactory>(
      (uid) => FirestoreFarmDataSource(
        db: db,
        storage: FirebaseStorage.instance,
        uid: uid,
      ),
    );
  } else {
    sl.registerSingleton<AuthRepository>(LocalAuthRepository(prefs));
    sl.registerSingleton<FarmDataSourceFactory>(
      (uid) => LocalFarmDataSource(prefs, uid),
    );
  }
}
