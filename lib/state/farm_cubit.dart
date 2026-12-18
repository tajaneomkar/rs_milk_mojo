import 'package:equatable/equatable.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';

import '../core/errors/app_exception.dart';
import '../core/utils/dates.dart';
import '../data/farm_repository.dart';
import '../domain/billing/billing.dart';
import '../domain/models/cow.dart';
import '../domain/models/customer.dart';
import '../domain/models/enums.dart';
import '../domain/models/expense.dart';
import '../domain/models/farm.dart';
import '../domain/models/milk_day.dart';
import '../domain/models/month_summary.dart';
import '../domain/models/payment.dart';

/// [version] increases after every data change so screens rebuild.
class FarmState extends Equatable {
  const FarmState(this.version);

  final int version;

  @override
  List<Object?> get props => [version];
}

/// Today's numbers for the home screen.
class DashboardData {
  const DashboardData({
    required this.activeCustomers,
    required this.todayMl,
    required this.todayPaise,
    required this.todayEntered,
    required this.monthSalesPaise,
    required this.monthReceivedPaise,
    required this.outstandingPaise,
  });

  final int activeCustomers;
  final int todayMl;
  final int todayPaise;
  final bool todayEntered;
  final int monthSalesPaise;
  final int monthReceivedPaise;
  final int outstandingPaise;
}

/// The signed-in farmer's data for all screens.
///
/// All write methods throw `AppException` (with a translation key) on failure,
/// so the UI can show a friendly message.
class FarmCubit extends Cubit<FarmState> {
  FarmCubit(this.repo) : super(const FarmState(0)) {
    // Load today's month in the background for the dashboard.
    loadMilkMonth(Month.current()).catchError((_) {});
  }

  final FarmRepository repo;
  static const _uuid = Uuid();

  static String newId() => _uuid.v4().replaceAll('-', '').substring(0, 20);

  void _changed() {
    if (!isClosed) emit(FarmState(state.version + 1));
  }

  ValueListenable<bool> get pendingSync => repo.source.pendingSync;
  bool get isLocalOnly => repo.source.isLocalOnly;

  ValueListenable<AppException?> get writeError => repo.source.writeError;

  /// Call when [writeError] fires: drops the rejected data from the screens.
  Future<void> handleRejectedWrite() async {
    repo.source.clearWriteError();
    try {
      await repo.reloadAfterRejectedWrite();
    } catch (e) {
      debugPrint('Reload after rejected write failed: $e');
    }
    _changed();
  }

  Farm get farm => repo.farm!;

  // ----------------------------------------------------------- Customers

  List<Customer> get customers {
    final list = repo.customers.values.toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  List<Customer> get activeCustomers =>
      customers.where((c) => c.active).toList();

  Customer? customer(String id) => repo.customers[id];

  Map<String, MonthSummary> get summaries => repo.summaries;

  /// Earliest month any customer has a bill (for month selectors).
  Month get firstMonth {
    var first = Month.current();
    for (final c in repo.customers.values) {
      if (c.startMonth.isBefore(first)) first = c.startMonth;
    }
    return first;
  }

  Future<Customer> saveCustomer(Customer c) async {
    final saved = await repo.saveCustomer(c);
    _changed();
    return saved;
  }

  Future<void> setCustomerActive(Customer c, bool active) async {
    await repo.saveCustomer(c.copyWith(active: active));
    _changed();
  }

  // ------------------------------------------------------------- Billing

  CustomerBill? bill(Customer c, Month m) =>
      Billing.billFor(c, m, repo.summaries);

  List<CustomerBill> bills(Month m) =>
      Billing.billsFor(customers, m, repo.summaries);

  int balance(Customer c) => Billing.currentBalance(c, repo.summaries);

  // ---------------------------------------------------------------- Milk

  bool isMilkMonthLoaded(Month m) => repo.isMilkMonthLoaded(m);

  Future<void> loadMilkMonth(Month m, {bool refresh = false}) async {
    await repo.milkDays(m, refresh: refresh);
    _changed();
  }

  List<MilkDay> milkDays(Month m) => repo.cachedMilkDays(m);

  MilkDay? milkDay(String dateKey, Shift shift) =>
      repo.cachedMilkDay(dateKey, shift);

  /// Customers who can receive milk on [dateKey] in [shift]: active, started
  /// by that date, and delivering in that shift. Customers who already have a
  /// saved entry for that round are always included so it can be corrected.
  List<Customer> customersForRound(String dateKey, Shift shift) {
    final saved = milkDay(dateKey, shift)?.entries ?? const {};
    return customers.where((c) {
      if (saved.containsKey(c.id)) return true;
      return c.active && c.startedBy(dateKey) && c.shift.includes(shift);
    }).toList();
  }

  /// Saves quantities (customerId -> ml) for one date and shift.
  Future<void> saveMilk(
    String dateKey,
    Shift shift,
    Map<String, int> quantities,
  ) async {
    final entries = <String, MilkEntry>{};
    quantities.forEach((cid, ml) {
      final c = repo.customers[cid];
      if (c == null) return;
      entries[cid] = MilkEntry(ml: ml, ratePaise: c.ratePaise);
    });
    await repo.saveMilkDay(
      MilkDay(dateKey: dateKey, shift: shift, entries: entries),
    );
    _changed();
  }

  // ------------------------------------------------------------ Payments

  List<Payment>? payments(Month billMonth) => repo.cachedPayments(billMonth);

  Future<void> loadPayments(Month billMonth, {bool refresh = false}) async {
    await repo.paymentsForBillMonth(billMonth, refresh: refresh);
    _changed();
  }

  Future<List<Payment>> paymentsForCustomer(String customerId) =>
      repo.paymentsForCustomer(customerId);

  Future<Payment> addPayment({
    required Customer customer,
    required Month billMonth,
    required int amountPaise,
    required DateTime date,
    required PaymentMethod method,
    String note = '',
  }) async {
    final p = await repo.savePayment(
      Payment(
        id: newId(),
        customerId: customer.id,
        amountPaise: amountPaise,
        dateKey: Dates.key(date),
        billMonth: billMonth.key,
        method: method,
        note: note.trim(),
        createdAt: DateTime.now(),
      ),
    );
    _changed();
    return p;
  }

  Future<void> updatePayment(Payment p) async {
    await repo.savePayment(p);
    _changed();
  }

  Future<void> deletePayment(Payment p) async {
    await repo.deletePayment(p);
    _changed();
  }

  // ---------------------------------------------------------------- Cows

  List<Cow> get cows {
    final list = [...repo.cows]
      ..sort((a, b) {
        if (a.active != b.active) return a.active ? -1 : 1;
        return a.name.toLowerCase().compareTo(b.name.toLowerCase());
      });
    return list;
  }

  Cow? cow(String id) {
    for (final c in repo.cows) {
      if (c.id == id) return c;
    }
    return null;
  }

  Future<Cow> saveCow(Cow cow, {Uint8List? photo}) async {
    final saved = await repo.saveCow(cow, photo: photo);
    _changed();
    return saved;
  }

  Future<Uint8List?> cowPhoto(String photoRef) => repo.cowPhoto(photoRef);

  // ------------------------------------------------------------ Expenses

  List<Expense>? expenses(Month m) => repo.cachedExpenses(m);

  Future<void> loadExpenses(Month m, {bool refresh = false}) async {
    await repo.expensesForMonth(m, refresh: refresh);
    _changed();
  }

  Future<List<Expense>> expensesForCow(String cowId) =>
      repo.expensesForCow(cowId);

  Future<void> saveExpense(Expense e, {Expense? previous}) async {
    await repo.saveExpense(e, previous: previous);
    await repo.expensesForMonth(Month.parse(e.month));
    _changed();
  }

  Future<void> deleteExpense(Expense e) async {
    await repo.deleteExpense(e);
    await repo.expensesForMonth(Month.parse(e.month));
    _changed();
  }

  // ----------------------------------------------------------- Dashboard

  DashboardData dashboard() {
    final now = Month.current();
    final todayKey = Dates.todayKey();
    var todayMl = 0, todayPaise = 0;
    var entered = false;
    for (final shift in Shift.values) {
      final day = milkDay(todayKey, shift);
      if (day == null) continue;
      entered = true;
      day.entries.forEach((cid, e) {
        todayMl += e.ml;
        todayPaise += e.amountPaise;
      });
    }
    final summary = repo.summaries[now.key];
    final sales = summary?.milk.values.fold<int>(0, (s, t) => s + t.paise) ?? 0;
    final received = summary?.paid.values.fold<int>(0, (s, v) => s + v) ?? 0;
    var outstanding = 0;
    for (final c in repo.customers.values) {
      final b = Billing.currentBalance(c, repo.summaries);
      if (b > 0) outstanding += b;
    }
    return DashboardData(
      activeCustomers: repo.customers.values.where((c) => c.active).length,
      todayMl: todayMl,
      todayPaise: todayPaise,
      todayEntered: entered,
      monthSalesPaise: sales,
      monthReceivedPaise: received,
      outstandingPaise: outstanding,
    );
  }

  // ------------------------------------------------------------- Reports

  Future<MonthReport> report(Month m) async {
    final results = await Future.wait([
      repo.paymentsReceivedIn(m),
      repo.expensesForMonth(m),
    ]);
    final received = (results[0] as List<Payment>).fold<int>(
      0,
      (s, p) => s + p.amountPaise,
    );
    final expenses = results[1] as List<Expense>;
    final summary = repo.summaries[m.key];
    var outstanding = 0;
    for (final b in bills(m)) {
      outstanding += b.duePaise;
    }
    return MonthReport(
      milkMl: summary?.milk.values.fold<int>(0, (s, t) => s + t.ml) ?? 0,
      salesPaise: summary?.milk.values.fold<int>(0, (s, t) => s + t.paise) ?? 0,
      receivedPaise: received,
      outstandingPaise: outstanding,
      dairyExpensePaise: expenses
          .where((e) => e.kind == ExpenseKind.dairy)
          .fold<int>(0, (s, e) => s + e.amountPaise),
      householdExpensePaise: expenses
          .where((e) => e.kind == ExpenseKind.household)
          .fold<int>(0, (s, e) => s + e.amountPaise),
    );
  }

  /// Reloads everything from storage (pull to refresh).
  Future<void> refreshAll() async {
    repo.clearCaches();
    await repo.loadBasics();
    await repo.milkDays(Month.current(), refresh: true);
    _changed();
  }
}
