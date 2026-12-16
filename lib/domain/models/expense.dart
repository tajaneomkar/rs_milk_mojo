import 'package:equatable/equatable.dart';

import '../../core/utils/dates.dart';
import 'enums.dart';

/// A dairy (business) or household (personal) expense.
///
/// A cow expense is simply a dairy expense with [cowId] set, so it is counted
/// in dairy totals exactly once.
class Expense extends Equatable {
  const Expense({
    required this.id,
    required this.kind,
    required this.category,
    required this.amountPaise,
    required this.dateKey,
    this.cowId,
    this.note = '',
    required this.createdAt,
  });

  final String id;
  final ExpenseKind kind;
  final ExpenseCategory category;
  final int amountPaise;
  final String dateKey;
  final String? cowId;
  final String note;
  final DateTime createdAt;

  String get month => dateKey.substring(0, 7);
  DateTime get date => Dates.parse(dateKey);

  Expense copyWith({
    ExpenseCategory? category,
    int? amountPaise,
    String? dateKey,
    String? cowId,
    bool clearCow = false,
    String? note,
  }) => Expense(
    id: id,
    kind: kind,
    category: category ?? this.category,
    amountPaise: amountPaise ?? this.amountPaise,
    dateKey: dateKey ?? this.dateKey,
    cowId: clearCow ? null : (cowId ?? this.cowId),
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind.name,
    'category': category.name,
    'amountPaise': amountPaise,
    'date': dateKey,
    'month': month,
    'cowId': cowId,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Expense.fromJson(Map<String, dynamic> j) => Expense(
    id: j['id'] as String,
    kind: ExpenseKind.parse(j['kind'] as String?),
    category: ExpenseCategory.parse(j['category'] as String?),
    amountPaise: (j['amountPaise'] as num).toInt(),
    dateKey: j['date'] as String,
    cowId: j['cowId'] as String?,
    note: (j['note'] as String?) ?? '',
    createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
  );

  @override
  List<Object?> get props => [
    id,
    kind,
    category,
    amountPaise,
    dateKey,
    cowId,
    note,
    createdAt,
  ];
}
