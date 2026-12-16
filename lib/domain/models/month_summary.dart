import 'package:equatable/equatable.dart';

/// Milk total for one customer in one month.
class MilkTotal extends Equatable {
  const MilkTotal({required this.ml, required this.paise});

  final int ml;
  final int paise;

  MilkTotal operator +(MilkTotal o) =>
      MilkTotal(ml: ml + o.ml, paise: paise + o.paise);

  Map<String, dynamic> toJson() => {'ml': ml, 'amount': paise};

  factory MilkTotal.fromJson(Map<String, dynamic> j) => MilkTotal(
    ml: (j['ml'] as num?)?.toInt() ?? 0,
    paise: (j['amount'] as num?)?.toInt() ?? 0,
  );

  @override
  List<Object?> get props => [ml, paise];
}

/// Per-customer totals for one month. Always derived from the saved milk
/// entries and payments of that month (recalculated whenever they change), so
/// previous-month balances can be carried forward without loading old data.
class MonthSummary extends Equatable {
  const MonthSummary({
    required this.month,
    this.milk = const {},
    this.paid = const {},
  });

  /// `yyyy-MM`
  final String month;

  /// customerId -> milk delivered in this month.
  final Map<String, MilkTotal> milk;

  /// customerId -> payments recorded against this month's bill.
  final Map<String, int> paid;

  MonthSummary copyWith({
    Map<String, MilkTotal>? milk,
    Map<String, int>? paid,
  }) => MonthSummary(
    month: month,
    milk: milk ?? this.milk,
    paid: paid ?? this.paid,
  );

  Map<String, dynamic> toJson() => {
    'month': month,
    'milk': milk.map((k, v) => MapEntry(k, v.toJson())),
    'paid': paid,
  };

  factory MonthSummary.fromJson(String month, Map<String, dynamic> j) {
    final milk = (j['milk'] as Map?) ?? const {};
    final paid = (j['paid'] as Map?) ?? const {};
    return MonthSummary(
      month: month,
      milk: milk.map(
        (k, v) => MapEntry(
          k as String,
          MilkTotal.fromJson(Map<String, dynamic>.from(v as Map)),
        ),
      ),
      paid: paid.map((k, v) => MapEntry(k as String, (v as num).toInt())),
    );
  }

  @override
  List<Object?> get props => [month, milk, paid];
}
