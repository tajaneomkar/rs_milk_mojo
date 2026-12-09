import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:get_it/get_it.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../config/firebase_options.dart';
import '../data/repositories/firebase_auth_repository.dart';
import '../data/repositories/firebase_dairy_repository.dart';
import '../data/repositories/local_auth_repository.dart';
import '../data/repositories/local_dairy_repository.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/dairy_repository.dart';
import '../state/app_cubit.dart';

final sl = GetIt.instance;

Future<void> configureDependencies({bool forceLocalForTest = false}) async {
  await sl.reset();

  final prefs = await SharedPreferences.getInstance();
  sl.registerSingleton<SharedPreferences>(prefs);

  var firebaseReady = false;
  if (!forceLocalForTest && DefaultFirebaseOptions.isConfigured) {
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      if (DefaultFirebaseOptions.useEmulator) {
        final host = DefaultFirebaseOptions.emulatorHost;
        await FirebaseAuth.instance.useAuthEmulator(host, 9099);
        FirebaseFirestore.instance.useFirestoreEmulator(host, 8080);
        await FirebaseStorage.instance.useStorageEmulator(host, 9199);
        FirebaseFunctions.instance.useFunctionsEmulator(host, 5001);
      }
      firebaseReady = true;
    } catch (_) {
      firebaseReady = false;
    }
  }

  if (firebaseReady) {
    sl.registerSingleton<AuthRepository>(
      FirebaseAuthRepository(FirebaseAuth.instance),
    );
    sl.registerSingleton<DairyRepository>(
      FirebaseDairyRepository(
        firestore: FirebaseFirestore.instance,
        storage: FirebaseStorage.instance,
        functions: FirebaseFunctions.instance,
        auth: FirebaseAuth.instance,
        prefs: prefs,
      ),
    );
  } else {
    sl.registerSingleton<AuthRepository>(LocalAuthRepository(prefs: prefs));
    sl.registerSingleton<DairyRepository>(LocalDairyRepository(prefs: prefs));
  }

  sl.registerFactory<AppCubit>(
    () => AppCubit(
      authRepo: sl<AuthRepository>(),
      dairyRepo: sl<DairyRepository>(),
    ),
  );
}
