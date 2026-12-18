import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/errors/app_exception.dart';
import '../../domain/models/cow.dart';
import '../../domain/models/customer.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/farm.dart';
import '../../domain/models/milk_day.dart';
import '../../domain/models/month_summary.dart';
import '../../domain/models/payment.dart';
import '../../domain/repositories/farm_data_source.dart';

/// Stores one farmer's data on this device (development mode, no Firebase).
///
/// Data is split by type and milk by month, so saving one day only rewrites
/// that month's milk, not the whole history.
class LocalFarmDataSource implements FarmDataSource {
  LocalFarmDataSource(this.prefs, this.uid);

  final SharedPreferences prefs;
  final String uid;

  String _k(String name) => 'rsm2.$uid.$name';

  static final _noPending = ValueNotifier<bool>(false);

  @override
  ValueListenable<bool> get pendingSync => _noPending;

  // Device storage never rejects a save after the fact.
  static final _noWriteError = ValueNotifier<AppException?>(null);

  @override
  ValueListenable<AppException?> get writeError => _noWriteError;

  @override
  void clearWriteError() {}

  @override
  bool get isLocalOnly => true;

  // ---------------------------------------------------------- helpers

  List<Map<String, dynamic>> _readList(String name) {
    final raw = prefs.getString(_k(name));
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> _writeList(String name, List<Map<String, dynamic>> list) =>
      prefs.setString(_k(name), jsonEncode(list));

  Map<String, dynamic> _readMap(String name) {
    final raw = prefs.getString(_k(name));
    if (raw == null || raw.isEmpty) return {};
    return Map<String, dynamic>.from(jsonDecode(raw) as Map);
  }

  Future<void> _writeMap(String name, Map<String, dynamic> map) =>
      prefs.setString(_k(name), jsonEncode(map));

  Future<void> _upsert(String name, Map<String, dynamic> json) async {
    final list = _readList(name);
    final i = list.indexWhere((e) => e['id'] == json['id']);
    if (i >= 0) {
      list[i] = json;
    } else {
      list.add(json);
    }
    await _writeList(name, list);
  }

  Future<void> _remove(String name, String id) async {
    final list = _readList(name)..removeWhere((e) => e['id'] == id);
    await _writeList(name, list);
  }

  // ------------------------------------------------------------- farm

  @override
  Future<Farm?> loadFarm() async {
    final raw = prefs.getString(_k('farm'));
    if (raw == null) return null;
    return Farm.fromJson(Map<String, dynamic>.from(jsonDecode(raw) as Map));
  }

  @override
  Future<void> saveFarm(Farm farm) =>
      prefs.setString(_k('farm'), jsonEncode(farm.toJson()));

  // -------------------------------------------------------- customers

  @override
  Future<List<Customer>> loadCustomers() async =>
      _readList('customers').map(Customer.fromJson).toList();

  @override
  Future<void> saveCustomer(Customer customer) =>
      _upsert('customers', customer.toJson());

  // -------------------------------------------------------- summaries

  @override
  Future<Map<String, MonthSummary>> loadSummaries() async {
    final map = _readMap('months');
    return map.map(
      (k, v) => MapEntry(
        k,
        MonthSummary.fromJson(k, Map<String, dynamic>.from(v as Map)),
      ),
    );
  }

  Future<void> _updateSummary(
    String month, {
    Map<String, MilkTotal>? milk,
    Map<String, int>? paid,
  }) async {
    final map = _readMap('months');
    final current = map[month] == null
        ? MonthSummary(month: month)
        : MonthSummary.fromJson(
            month,
            Map<String, dynamic>.from(map[month] as Map),
          );
    map[month] = current.copyWith(milk: milk, paid: paid).toJson();
    await _writeMap('months', map);
  }

  // ------------------------------------------------------------- milk

  @override
  Future<List<MilkDay>> loadMilkDays(String month) async {
    final map = _readMap('milk.$month');
    return map.values
        .map((v) => MilkDay.fromJson(Map<String, dynamic>.from(v as Map)))
        .toList();
  }

  @override
  Future<void> saveMilkDay(
    MilkDay day,
    Map<String, MilkTotal> monthMilk,
  ) async {
    final month = day.month.key;
    final map = _readMap('milk.$month');
    map[day.id] = day.toJson();
    await _writeMap('milk.$month', map);
    await _updateSummary(month, milk: monthMilk);
  }

  // --------------------------------------------------------- payments

  List<Payment> _payments() =>
      _readList('payments').map(Payment.fromJson).toList();

  @override
  Future<List<Payment>> loadPaymentsForBillMonth(String month) async =>
      _payments().where((p) => p.billMonth == month).toList();

  @override
  Future<List<Payment>> loadPaymentsForDateMonth(String month) async =>
      _payments().where((p) => p.dateMonth == month).toList();

  @override
  Future<List<Payment>> loadPaymentsForCustomer(String customerId) async =>
      _payments().where((p) => p.customerId == customerId).toList();

  @override
  Future<void> savePayment(Payment payment, Map<String, int> monthPaid) async {
    await _upsert('payments', payment.toJson());
    await _updateSummary(payment.billMonth, paid: monthPaid);
  }

  @override
  Future<void> deletePayment(
    Payment payment,
    Map<String, int> monthPaid,
  ) async {
    await _remove('payments', payment.id);
    await _updateSummary(payment.billMonth, paid: monthPaid);
  }

  // ------------------------------------------------------------- cows

  @override
  Future<List<Cow>> loadCows() async =>
      _readList('cows').map(Cow.fromJson).toList();

  @override
  Future<void> saveCow(Cow cow) => _upsert('cows', cow.toJson());

  @override
  Future<String> saveCowPhoto(String cowId, Uint8List bytes) async {
    final ref = 'local:$cowId';
    await prefs.setString(_k('photo.$cowId'), base64Encode(bytes));
    return ref;
  }

  @override
  Future<Uint8List?> loadCowPhoto(String photoRef) async {
    if (!photoRef.startsWith('local:')) return null;
    final raw = prefs.getString(_k('photo.${photoRef.substring(6)}'));
    return raw == null ? null : base64Decode(raw);
  }

  // --------------------------------------------------------- expenses

  List<Expense> _expenses() =>
      _readList('expenses').map(Expense.fromJson).toList();

  @override
  Future<List<Expense>> loadExpensesForMonth(String month) async =>
      _expenses().where((e) => e.month == month).toList();

  @override
  Future<List<Expense>> loadExpensesForCow(String cowId) async =>
      _expenses().where((e) => e.cowId == cowId).toList();

  @override
  Future<void> saveExpense(Expense expense) =>
      _upsert('expenses', expense.toJson());

  @override
  Future<void> deleteExpense(Expense expense) =>
      _remove('expenses', expense.id);
}
