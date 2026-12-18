import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/cow.dart';
import '../../domain/models/customer.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/farm.dart';
import '../../domain/models/milk_day.dart';
import '../../domain/models/month_summary.dart';
import '../../domain/models/payment.dart';
import '../../domain/repositories/farm_data_source.dart';

/// Cloud Firestore storage for one farmer.
///
/// Layout (farm id == the farmer's Firebase Auth uid):
///   farms/{uid}                         farm profile
///   farms/{uid}/customers/{id}
///   farms/{uid}/milkDays/{yyyy-MM-dd_shift}  all customers' milk for a round
///   farms/{uid}/months/{yyyy-MM}             per-customer milk & paid totals
///   farms/{uid}/payments/{id}
///   farms/{uid}/cows/{id}
///   farms/{uid}/expenses/{id}
///
/// Offline: Firestore keeps writes on the phone and uploads them later. The UI
/// only waits a moment for the server, so buttons don't hang on a slow
/// network. If a write is still not confirmed after a few seconds,
/// [pendingSync] turns true until the upload finishes. If the server rejects
/// the write, however late, [writeError] is set.
class FirestoreFarmDataSource implements FarmDataSource {
  FirestoreFarmDataSource({
    required this.db,
    required this.storage,
    required this.uid,
  });

  final FirebaseFirestore db;
  final FirebaseStorage storage;
  final String uid;

  final _pending = ValueNotifier<bool>(false);
  final _writeError = ValueNotifier<AppException?>(null);

  @override
  ValueListenable<AppException?> get writeError => _writeError;

  @override
  void clearWriteError() => _writeError.value = null;

  @override
  ValueListenable<bool> get pendingSync => _pending;

  @override
  bool get isLocalOnly => false;

  DocumentReference<Map<String, dynamic>> get _farm =>
      db.collection('farms').doc(uid);

  CollectionReference<Map<String, dynamic>> _col(String name) =>
      _farm.collection(name);

  static AppException _map(Object e) {
    if (e is AppException) return e;
    if (e is FirebaseException) {
      switch (e.code) {
        case 'permission-denied':
        case 'unauthenticated':
          return AppException('err_permission', detail: e.message);
        case 'unavailable':
        case 'deadline-exceeded':
          return AppException('err_network', detail: e.message);
      }
      return AppException('err_generic', detail: '${e.code}: ${e.message}');
    }
    return AppException('err_generic', detail: '$e');
  }

  Future<T> _read<T>(Future<T> Function() fn) async {
    try {
      return await fn();
    } catch (e) {
      throw _map(e);
    }
  }

  Future<void> _commit(Future<void> write) async {
    try {
      await write.timeout(const Duration(milliseconds: 500));
    } on TimeoutException {
      // Already in the local cache; finish waiting in the background.
      unawaited(_watch(write));
    } catch (e) {
      throw _map(e);
    }
  }

  Future<void> _watch(Future<void> write) async {
    final slow = Timer(const Duration(milliseconds: 5500), () {
      _pending.value = true;
      unawaited(_clearPendingWhenUploaded());
    });
    // No timeout on the write itself: a rejection can arrive at any time.
    try {
      await write;
    } catch (e) {
      debugPrint('Background write failed: $e');
      _writeError.value = _map(e);
    } finally {
      slow.cancel();
    }
  }

  Future<void> _clearPendingWhenUploaded() async {
    try {
      await db.waitForPendingWrites();
    } catch (e) {
      debugPrint('Waiting for pending writes failed: $e');
    }
    _pending.value = false;
  }

  List<T> _docs<T>(
    QuerySnapshot<Map<String, dynamic>> snap,
    T Function(Map<String, dynamic>) fromJson,
  ) => snap.docs.map((d) => fromJson({...d.data(), 'id': d.id})).toList();

  // ------------------------------------------------------------- farm

  @override
  Future<Farm?> loadFarm() => _read(() async {
    final snap = await _farm.get();
    final data = snap.data();
    return data == null ? null : Farm.fromJson({...data, 'id': uid});
  });

  @override
  Future<void> saveFarm(Farm farm) => _commit(_farm.set(farm.toJson()));

  // -------------------------------------------------------- customers

  @override
  Future<List<Customer>> loadCustomers() => _read(
    () async => _docs(await _col('customers').get(), Customer.fromJson),
  );

  @override
  Future<void> saveCustomer(Customer customer) =>
      _commit(_col('customers').doc(customer.id).set(customer.toJson()));

  // -------------------------------------------------------- summaries

  @override
  Future<Map<String, MonthSummary>> loadSummaries() => _read(() async {
    final snap = await _col('months').get();
    return {
      for (final d in snap.docs) d.id: MonthSummary.fromJson(d.id, d.data()),
    };
  });

  // ------------------------------------------------------------- milk

  @override
  Future<List<MilkDay>> loadMilkDays(String month) => _read(() async {
    final snap = await _col('milkDays').where('month', isEqualTo: month).get();
    return snap.docs.map((d) => MilkDay.fromJson(d.data())).toList();
  });

  @override
  Future<void> saveMilkDay(MilkDay day, Map<String, MilkTotal> monthMilk) {
    final month = day.month.key;
    final batch = db.batch()
      ..set(_col('milkDays').doc(day.id), day.toJson())
      ..set(_col('months').doc(month), {
        'month': month,
        'milk': monthMilk.map((k, v) => MapEntry(k, v.toJson())),
      }, SetOptions(mergeFields: const ['month', 'milk']));
    return _commit(batch.commit());
  }

  // --------------------------------------------------------- payments

  Future<List<Payment>> _paymentsWhere(String field, String value) => _read(
    () async => _docs(
      await _col('payments').where(field, isEqualTo: value).get(),
      Payment.fromJson,
    ),
  );

  @override
  Future<List<Payment>> loadPaymentsForBillMonth(String month) =>
      _paymentsWhere('billMonth', month);

  @override
  Future<List<Payment>> loadPaymentsForDateMonth(String month) =>
      _paymentsWhere('dateMonth', month);

  @override
  Future<List<Payment>> loadPaymentsForCustomer(String customerId) =>
      _paymentsWhere('customerId', customerId);

  WriteBatch _paidBatch(String month, Map<String, int> paid) => db.batch()
    ..set(_col('months').doc(month), {
      'month': month,
      'paid': paid,
    }, SetOptions(mergeFields: const ['month', 'paid']));

  @override
  Future<void> savePayment(Payment payment, Map<String, int> monthPaid) {
    final batch = _paidBatch(payment.billMonth, monthPaid)
      ..set(_col('payments').doc(payment.id), payment.toJson());
    return _commit(batch.commit());
  }

  @override
  Future<void> deletePayment(Payment payment, Map<String, int> monthPaid) {
    final batch = _paidBatch(payment.billMonth, monthPaid)
      ..delete(_col('payments').doc(payment.id));
    return _commit(batch.commit());
  }

  // ------------------------------------------------------------- cows

  @override
  Future<List<Cow>> loadCows() =>
      _read(() async => _docs(await _col('cows').get(), Cow.fromJson));

  @override
  Future<void> saveCow(Cow cow) =>
      _commit(_col('cows').doc(cow.id).set(cow.toJson()));

  @override
  Future<String> saveCowPhoto(String cowId, Uint8List bytes) async {
    final path = 'farms/$uid/cows/$cowId.png';
    try {
      await storage
          .ref(path)
          .putData(bytes, SettableMetadata(contentType: 'image/png'))
          .timeout(const Duration(seconds: 40));
      return path;
    } on TimeoutException {
      throw const AppException('err_photo_upload');
    } catch (e) {
      throw _map(e);
    }
  }

  @override
  Future<Uint8List?> loadCowPhoto(String photoRef) =>
      _read(() => storage.ref(photoRef).getData(4 * 1024 * 1024));

  // --------------------------------------------------------- expenses

  @override
  Future<List<Expense>> loadExpensesForMonth(String month) => _read(
    () async => _docs(
      await _col('expenses').where('month', isEqualTo: month).get(),
      Expense.fromJson,
    ),
  );

  @override
  Future<List<Expense>> loadExpensesForCow(String cowId) => _read(
    () async => _docs(
      await _col('expenses').where('cowId', isEqualTo: cowId).get(),
      Expense.fromJson,
    ),
  );

  @override
  Future<void> saveExpense(Expense expense) =>
      _commit(_col('expenses').doc(expense.id).set(expense.toJson()));

  @override
  Future<void> deleteExpense(Expense expense) =>
      _commit(_col('expenses').doc(expense.id).delete());
}
