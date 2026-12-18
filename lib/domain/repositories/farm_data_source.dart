import 'package:flutter/foundation.dart';

import '../../core/errors/app_exception.dart';

import '../models/cow.dart';
import '../models/customer.dart';
import '../models/expense.dart';
import '../models/farm.dart';
import '../models/milk_day.dart';
import '../models/month_summary.dart';
import '../models/payment.dart';

/// Raw storage for ONE farmer's data. Implementations: local device storage
/// (development) and Cloud Firestore (production).
///
/// Business rules are NOT implemented here; they live in `FarmRepository`,
/// which wraps a data source so both storages behave identically.
abstract class FarmDataSource {
  /// True while some saved changes are only on this device (offline).
  ValueListenable<bool> get pendingSync;

  /// Set when a save that already returned to the UI is rejected later.
  ValueListenable<AppException?> get writeError;
  void clearWriteError();

  /// True when the data is stored only on this device.
  bool get isLocalOnly;

  Future<Farm?> loadFarm();
  Future<void> saveFarm(Farm farm);

  Future<List<Customer>> loadCustomers();
  Future<void> saveCustomer(Customer customer);

  Future<Map<String, MonthSummary>> loadSummaries();

  Future<List<MilkDay>> loadMilkDays(String month);

  /// Saves one date+shift and replaces the month's milk totals, atomically.
  Future<void> saveMilkDay(MilkDay day, Map<String, MilkTotal> monthMilk);

  Future<List<Payment>> loadPaymentsForBillMonth(String month);
  Future<List<Payment>> loadPaymentsForDateMonth(String month);
  Future<List<Payment>> loadPaymentsForCustomer(String customerId);

  /// Saves the payment and replaces its bill month's paid totals, atomically.
  Future<void> savePayment(Payment payment, Map<String, int> monthPaid);
  Future<void> deletePayment(Payment payment, Map<String, int> monthPaid);

  Future<List<Cow>> loadCows();
  Future<void> saveCow(Cow cow);
  Future<String> saveCowPhoto(String cowId, Uint8List bytes);
  Future<Uint8List?> loadCowPhoto(String photoRef);

  Future<List<Expense>> loadExpensesForMonth(String month);
  Future<List<Expense>> loadExpensesForCow(String cowId);
  Future<void> saveExpense(Expense expense);
  Future<void> deleteExpense(Expense expense);
}
