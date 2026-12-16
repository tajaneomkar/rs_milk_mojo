import 'package:equatable/equatable.dart';

import '../../core/utils/dates.dart';
import '../../core/utils/money.dart';
import 'enums.dart';

/// Milk given to one customer in one delivery round.
class MilkEntry extends Equatable {
  const MilkEntry({required this.ml, required this.ratePaise});

  /// 0 means "no milk" was recorded for that round.
  final int ml;

  /// Rate per litre that applied on that day. Kept even if the customer's
  /// rate changes later, so old bills never change silently.
  final int ratePaise;

  int get amountPaise => Money.lineCharge(ml, ratePaise);

  Map<String, dynamic> toJson() => {'ml': ml, 'rate': ratePaise};

  factory MilkEntry.fromJson(Map<String, dynamic> j) => MilkEntry(
    ml: (j['ml'] as num?)?.toInt() ?? 0,
    ratePaise: (j['rate'] as num?)?.toInt() ?? 0,
  );

  @override
  List<Object?> get props => [ml, ratePaise];
}

/// All milk entries for one date and one shift.
///
/// Stored as a single record whose id is `yyyy-MM-dd_shift`. The entries are a
/// map keyed by customer id, so one customer can never have two entries for
/// the same date and shift.
class MilkDay extends Equatable {
  const MilkDay({
    required this.dateKey,
    required this.shift,
    required this.entries,
    this.updatedAt,
  });

  final String dateKey;
  final Shift shift;
  final Map<String, MilkEntry> entries;
  final DateTime? updatedAt;

  static String makeId(String dateKey, Shift shift) =>
      '${dateKey}_${shift.name}';

  String get id => makeId(dateKey, shift);
  Month get month => Month.ofDateKey(dateKey);

  int get totalMl => entries.values.fold(0, (s, e) => s + e.ml);
  int get totalPaise => entries.values.fold(0, (s, e) => s + e.amountPaise);

  Map<String, dynamic> toJson() => {
    'date': dateKey,
    'month': month.key,
    'shift': shift.name,
    'entries': entries.map((k, v) => MapEntry(k, v.toJson())),
    'updatedAt': (updatedAt ?? DateTime.now()).toIso8601String(),
  };

  factory MilkDay.fromJson(Map<String, dynamic> j) {
    final raw = (j['entries'] as Map?) ?? const {};
    return MilkDay(
      dateKey: j['date'] as String,
      shift: Shift.parse(j['shift'] as String?),
      entries: raw.map(
        (k, v) => MapEntry(
          k as String,
          MilkEntry.fromJson(Map<String, dynamic>.from(v as Map)),
        ),
      ),
      updatedAt: DateTime.tryParse('${j['updatedAt']}'),
    );
  }

  @override
  List<Object?> get props => [dateKey, shift, entries];
}
