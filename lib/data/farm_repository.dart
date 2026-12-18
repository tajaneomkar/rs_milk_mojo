import 'package:flutter/foundation.dart';

import '../core/errors/app_exception.dart';
import '../core/utils/dates.dart';
import '../domain/billing/billing.dart';
import '../domain/billing/domain_rules.dart';
import '../domain/models/cow.dart';
import '../domain/models/customer.dart';
import '../domain/models/enums.dart';
import '../domain/models/expense.dart';
import '../domain/models/farm.dart';
import '../domain/models/milk_day.dart';
import '../domain/models/month_summary.dart';
import '../domain/models/payment.dart';
import '../domain/repositories/farm_data_source.dart';

/// Single entry point to one farmer's data.
///
/// * Validates every write with [DomainRules] (same rules for local and
///   Firebase storage).
/// * Keeps month totals ([MonthSummary]) in step with milk entries and
///   payments, so balances carry forward correctly and nothing is counted
///   twice.
/// * Caches only what was requested (customers, cows, totals and the months
///   that were opened) so old phones stay fast.
class FarmRepository {
  FarmRepository(this.source);

  final FarmDataSource source;

  Farm? farm;
  final Map<String, Customer> customers = {};
  final List<Cow> cows = [];
  final Map<String, MonthSummary> summaries = {};

  final Map<String, Map<String, MilkDay>> _milk = {};
  final Map<String, List<Payment>> _paymentsByBillMonth = {};
  final Map<String, List<Expense>> _expensesByMonth = {};
  final Map<String, Uint8List?> _photos = {};

  Future<void> loadBasics() async {
    final results = await Future.wait([
      source.loadFarm(),
      source.loadCustomers(),
      source.loadCows(),
      source.loadSummaries(),
    ]);
    farm = results[0] as Farm?;
    customers
      ..clear()
      ..addEntries(
        (results[1] as List<Customer>).map((c) => MapEntry(c.id, c)),
      );
    cows
      ..clear()
      ..addAll(results[2] as List<Cow>);
    summaries
      ..clear()
      ..addAll(results[3] as Map<String, MonthSummary>);
  }

  /// Forget cached months so the next read comes from storage.
  void clearCaches() {
    _milk.clear();
    _paymentsByBillMonth.clear();
    _expensesByMonth.clear();
  }

  /// Replaces everything held in memory with what storage really contains,
  /// after a save that looked successful was rejected.
  Future<void> reloadAfterRejectedWrite() async {
    final previousFarm = farm;
    await loadBasics();
    farm ??= previousFarm;
    await Future.wait([
      for (final k in _milk.keys.toList())
        milkDays(Month.parse(k), refresh: true),
      for (final k in _paymentsByBillMonth.keys.toList())
        paymentsForBillMonth(Month.parse(k), refresh: true),
      for (final k in _expensesByMonth.keys.toList())
        expensesForMonth(Month.parse(k), refresh: true),
    ]);
  }

  // ---------------------------------------------------------------- Farm

  Future<Farm> saveFarm(Farm f) async {
    DomainRules.farm(f);
    await source.saveFarm(f);
    farm = f;
    return f;
  }

  // ----------------------------------------------------------- Customers

  Future<Customer> saveCustomer(Customer c) async {
    DomainRules.customer(c);
    final old = customers[c.id];
    if (old != null && c.startDate.isAfter(old.startDate)) {
      await _ensureNothingBefore(c);
    }
    await source.saveCustomer(c);
    customers[c.id] = c;
    // A changed start date can change which entries are billable.
    if (old != null && old.startDate != c.startDate) {
      await _recalculateMilkMonth(c.startMonth);
    }
    return c;
  }

  /// Moving the start date later must not hide saved milk or payments.
  Future<void> _ensureNothingBefore(Customer c) async {
    final startKey = c.startMonth.key;
    for (final s in summaries.values) {
      if (s.month.compareTo(startKey) < 0 &&
          ((s.milk[c.id]?.ml ?? 0) > 0 || (s.paid[c.id] ?? 0) > 0)) {
        throw const AppException('err_records_before_start');
      }
    }
    final days = await milkDays(c.startMonth);
    for (final d in days) {
      final e = d.entries[c.id];
      if (e != null && e.ml > 0 && !c.startedBy(d.dateKey)) {
        throw const AppException('err_records_before_start');
      }
    }
    final pays = await source.loadPaymentsForCustomer(c.id);
    if (pays.any((p) => p.billMonth.compareTo(startKey) < 0)) {
      throw const AppException('err_records_before_start');
    }
  }

  // ---------------------------------------------------------------- Milk

  bool isMilkMonthLoaded(Month m) => _milk.containsKey(m.key);

  Future<List<MilkDay>> milkDays(Month m, {bool refresh = false}) async {
    if (refresh || !_milk.containsKey(m.key)) {
      final days = await source.loadMilkDays(m.key);
      _milk[m.key] = {for (final d in days) d.id: d};
    }
    return _milk[m.key]!.values.toList();
  }

  List<MilkDay> cachedMilkDays(Month m) =>
      _milk[m.key]?.values.toList() ?? const [];

  MilkDay? cachedMilkDay(String dateKey, Shift shift) =>
      _milk[Month.ofDateKey(dateKey).key]?[MilkDay.makeId(dateKey, shift)];

  /// Saves the milk for one date and shift. Entries that already existed keep
  /// the rate they were saved with; new entries use the given rate.
  Future<MilkDay> saveMilkDay(MilkDay day) async {
    DomainRules.milkDay(day, customers);
    final month = day.month;
    await milkDays(month);
    final existing = _milk[month.key]![day.id];
    final merged = <String, MilkEntry>{...?existing?.entries};
    day.entries.forEach((cid, e) {
      final old = existing?.entries[cid];
      merged[cid] = old != null
          ? MilkEntry(ml: e.ml, ratePaise: old.ratePaise)
          : e;
    });
    final saved = MilkDay(
      dateKey: day.dateKey,
      shift: day.shift,
      entries: merged,
      updatedAt: DateTime.now(),
    );
    final monthDays = Map<String, MilkDay>.from(_milk[month.key]!)
      ..[saved.id] = saved;
    final totals = Billing.milkTotals(monthDays.values, customers);
    await source.saveMilkDay(saved, totals);
    _milk[month.key] = monthDays;
    summaries[month.key] =
        (summaries[month.key] ?? MonthSummary(month: month.key)).copyWith(
          milk: totals,
        );
    return saved;
  }

  Future<void> _recalculateMilkMonth(Month m) async {
    final days = await milkDays(m);
    if (days.isEmpty) return;
    final totals = Billing.milkTotals(days, customers);
    final current = summaries[m.key];
    if (current != null && mapEquals(current.milk, totals)) return;
    // Re-save the latest day to persist the recalculated totals atomically.
    await source.saveMilkDay(days.last, totals);
    summaries[m.key] = (current ?? MonthSummary(month: m.key)).copyWith(
      milk: totals,
    );
  }

  // ------------------------------------------------------------ Payments

  Future<List<Payment>> paymentsForBillMonth(
    Month m, {
    bool refresh = false,
  }) async {
    if (refresh || !_paymentsByBillMonth.containsKey(m.key)) {
      final list = await source.loadPaymentsForBillMonth(m.key);
      list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
      _paymentsByBillMonth[m.key] = list;
    }
    return List.unmodifiable(_paymentsByBillMonth[m.key]!);
  }

  List<Payment>? cachedPayments(Month m) => _paymentsByBillMonth[m.key];

  Future<List<Payment>> paymentsReceivedIn(Month m) =>
      source.loadPaymentsForDateMonth(m.key);

  Future<List<Payment>> paymentsForCustomer(String customerId) async {
    final list = await source.loadPaymentsForCustomer(customerId);
    list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return list;
  }

  Future<Payment> savePayment(Payment p) async {
    final c = customers[p.customerId];
    if (c == null) throw const AppException('err_generic');
    DomainRules.payment(p, c);
    final month = Month.parse(p.billMonth);
    final list = [...await paymentsForBillMonth(month)]
      ..removeWhere((x) => x.id == p.id)
      ..add(p);
    final paid = Billing.paidTotals(list);
    await source.savePayment(p, paid);
    list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    _paymentsByBillMonth[month.key] = list;
    summaries[month.key] =
        (summaries[month.key] ?? MonthSummary(month: month.key)).copyWith(
          paid: paid,
        );
    return p;
  }

  Future<void> deletePayment(Payment p) async {
    final month = Month.parse(p.billMonth);
    final list = [...await paymentsForBillMonth(month)]
      ..removeWhere((x) => x.id == p.id);
    final paid = Billing.paidTotals(list);
    await source.deletePayment(p, paid);
    _paymentsByBillMonth[month.key] = list;
    summaries[month.key] =
        (summaries[month.key] ?? MonthSummary(month: month.key)).copyWith(
          paid: paid,
        );
  }

  // ---------------------------------------------------------------- Cows

  Future<Cow> saveCow(Cow cow, {Uint8List? photo}) async {
    DomainRules.cow(cow);
    var toSave = cow;
    if (photo != null) {
      final ref = await source.saveCowPhoto(cow.id, photo);
      toSave = cow.copyWith(photoRef: ref);
      _photos[ref] = photo;
    }
    await source.saveCow(toSave);
    final i = cows.indexWhere((c) => c.id == toSave.id);
    if (i >= 0) {
      cows[i] = toSave;
    } else {
      cows.add(toSave);
    }
    return toSave;
  }

  Future<Uint8List?> cowPhoto(String photoRef) async {
    if (_photos.containsKey(photoRef)) return _photos[photoRef];
    try {
      final bytes = await source.loadCowPhoto(photoRef);
      _photos[photoRef] = bytes;
      return bytes;
    } catch (_) {
      return null; // offline or missing: show placeholder
    }
  }

  // ------------------------------------------------------------ Expenses

  Future<List<Expense>> expensesForMonth(
    Month m, {
    bool refresh = false,
  }) async {
    if (refresh || !_expensesByMonth.containsKey(m.key)) {
      final list = await source.loadExpensesForMonth(m.key);
      list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
      _expensesByMonth[m.key] = list;
    }
    return List.unmodifiable(_expensesByMonth[m.key]!);
  }

  List<Expense>? cachedExpenses(Month m) => _expensesByMonth[m.key];

  Future<List<Expense>> expensesForCow(String cowId) async {
    final list = await source.loadExpensesForCow(cowId);
    list.sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return list;
  }

  Future<Expense> saveExpense(Expense e, {Expense? previous}) async {
    DomainRules.expense(e);
    await source.saveExpense(e);
    // Update loaded months in place, so saving doesn't wait for a download.
    if (previous != null) {
      _expensesByMonth[previous.month]?.removeWhere((x) => x.id == previous.id);
    }
    _expensesByMonth[e.month]
      ?..removeWhere((x) => x.id == e.id)
      ..add(e)
      ..sort((a, b) => b.dateKey.compareTo(a.dateKey));
    return e;
  }

  Future<void> deleteExpense(Expense e) async {
    await source.deleteExpense(e);
    _expensesByMonth[e.month]?.removeWhere((x) => x.id == e.id);
  }
}
