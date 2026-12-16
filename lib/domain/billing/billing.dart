import '../../core/utils/dates.dart';
import '../models/customer.dart';
import '../models/enums.dart';
import '../models/milk_day.dart';
import '../models/month_summary.dart';
import '../models/payment.dart';

enum BillStatus {
  paid,
  partial,
  unpaid,

  /// Nothing to pay and nothing paid (e.g. no milk this month, no dues).
  none;

  String get l10nKey => 'status_$name';
}

/// One customer's bill for one month.
///
///   Total payable = Previous outstanding + This month's milk amount
///   Remaining     = Total payable − Paid against this month's bill
///
/// A negative remaining amount is advance (credit) and automatically reduces
/// the next month's payable amount.
class CustomerBill {
  const CustomerBill({
    required this.customer,
    required this.month,
    required this.milkMl,
    required this.milkPaise,
    required this.previousPaise,
    required this.paidPaise,
  });

  final Customer customer;
  final Month month;
  final int milkMl;
  final int milkPaise;

  /// Balance carried from earlier months (negative = advance).
  final int previousPaise;
  final int paidPaise;

  int get payablePaise => previousPaise + milkPaise;
  int get remainingPaise => payablePaise - paidPaise;

  /// Amount still to collect (never negative).
  int get duePaise => remainingPaise > 0 ? remainingPaise : 0;

  /// Advance held for the customer (never negative).
  int get advancePaise => remainingPaise < 0 ? -remainingPaise : 0;

  String get billId => '${customer.id}_${month.key}';

  BillStatus get status {
    if (remainingPaise <= 0) {
      return (payablePaise == 0 && paidPaise == 0)
          ? BillStatus.none
          : BillStatus.paid;
    }
    return paidPaise > 0 ? BillStatus.partial : BillStatus.unpaid;
  }

  bool get isEmpty => milkPaise == 0 && previousPaise == 0 && paidPaise == 0;
}

/// One printed line of a bill.
class BillLine {
  const BillLine({
    required this.dateKey,
    required this.shift,
    required this.ml,
    required this.ratePaise,
    required this.amountPaise,
  });

  final String dateKey;
  final Shift shift;
  final int ml;
  final int ratePaise;
  final int amountPaise;
}

class Billing {
  Billing._();

  /// Bill for [customer] in [month]. Returns null for months before the
  /// customer's start date, so no bill can ever exist for them.
  static CustomerBill? billFor(
    Customer customer,
    Month month,
    Map<String, MonthSummary> summaries,
  ) {
    if (!customer.hasBillFor(month)) return null;
    final key = month.key;
    var previous = customer.openingBalancePaise;
    final startKey = customer.startMonth.key;
    for (final s in summaries.values) {
      if (s.month.compareTo(key) < 0 && s.month.compareTo(startKey) >= 0) {
        previous +=
            (s.milk[customer.id]?.paise ?? 0) - (s.paid[customer.id] ?? 0);
      }
    }
    final current = summaries[key];
    final milk = current?.milk[customer.id];
    return CustomerBill(
      customer: customer,
      month: month,
      milkMl: milk?.ml ?? 0,
      milkPaise: milk?.paise ?? 0,
      previousPaise: previous,
      paidPaise: current?.paid[customer.id] ?? 0,
    );
  }

  /// Bills for every customer who has a bill in [month]. Customers who have
  /// stopped are included only while they still have something to show.
  static List<CustomerBill> billsFor(
    Iterable<Customer> customers,
    Month month,
    Map<String, MonthSummary> summaries,
  ) {
    final result = <CustomerBill>[];
    for (final c in customers) {
      final bill = billFor(c, month, summaries);
      if (bill == null) continue;
      if (!c.active && bill.isEmpty) continue;
      result.add(bill);
    }
    return result;
  }

  /// Today's balance for the customer (current month's remaining amount).
  static int currentBalance(Customer c, Map<String, MonthSummary> summaries) {
    final now = Month.current();
    final month = c.startMonth.isAfter(now) ? c.startMonth : now;
    return billFor(c, month, summaries)?.remainingPaise ?? 0;
  }

  /// Milk totals per customer for a month, computed from its saved days.
  static Map<String, MilkTotal> milkTotals(
    Iterable<MilkDay> days,
    Map<String, Customer> customers,
  ) {
    final totals = <String, MilkTotal>{};
    for (final day in days) {
      day.entries.forEach((cid, e) {
        final c = customers[cid];
        // Entries before a customer's start date are never billed.
        if (c != null && !c.startedBy(day.dateKey)) return;
        if (e.ml <= 0) return;
        totals[cid] =
            (totals[cid] ?? const MilkTotal(ml: 0, paise: 0)) +
            MilkTotal(ml: e.ml, paise: e.amountPaise);
      });
    }
    return totals;
  }

  /// Payments per customer for a bill month.
  static Map<String, int> paidTotals(Iterable<Payment> payments) {
    final totals = <String, int>{};
    for (final p in payments) {
      totals[p.customerId] = (totals[p.customerId] ?? 0) + p.amountPaise;
    }
    return totals;
  }

  /// Day-by-day lines for a customer's bill (only days with milk).
  static List<BillLine> linesFor(String customerId, Iterable<MilkDay> days) {
    final lines = <BillLine>[];
    for (final d in days) {
      final e = d.entries[customerId];
      if (e == null || e.ml <= 0) continue;
      lines.add(
        BillLine(
          dateKey: d.dateKey,
          shift: d.shift,
          ml: e.ml,
          ratePaise: e.ratePaise,
          amountPaise: e.amountPaise,
        ),
      );
    }
    lines.sort((a, b) {
      final c = a.dateKey.compareTo(b.dateKey);
      return c != 0 ? c : a.shift.index.compareTo(b.shift.index);
    });
    return lines;
  }
}

/// Simple monthly financial summary for the Reports screen.
class MonthReport {
  const MonthReport({
    required this.milkMl,
    required this.salesPaise,
    required this.receivedPaise,
    required this.outstandingPaise,
    required this.dairyExpensePaise,
    required this.householdExpensePaise,
  });

  final int milkMl;

  /// Milk billed in the month.
  final int salesPaise;

  /// Cash actually received in the month (by payment date).
  final int receivedPaise;

  /// Still to collect from customers at the end of the month.
  final int outstandingPaise;
  final int dairyExpensePaise;
  final int householdExpensePaise;

  /// Milk sales − dairy expenses. Household expenses are not included.
  int get profitPaise => salesPaise - dairyExpensePaise;

  /// Cash received − dairy expenses.
  int get cashFlowPaise => receivedPaise - dairyExpensePaise;
}
