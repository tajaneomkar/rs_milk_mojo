import 'package:equatable/equatable.dart';
import 'enums.dart';

class Expense extends Equatable {
  const Expense({
    required this.id,
    required this.farmId,
    required this.amountPaise,
    required this.expenseDate,
    required this.category,
    this.receiptUrl,
    this.notes = '',
    required this.recordedByUid,
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final int amountPaise;
  final DateTime expenseDate;
  final ExpenseCategory category;
  final String? receiptUrl;
  final String notes;
  final String recordedByUid;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'amountPaise': amountPaise,
        'expenseDate': expenseDate.toIso8601String(),
        'category': category.value,
        'receiptUrl': receiptUrl,
        'notes': notes,
        'recordedByUid': recordedByUid,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Expense.fromJson(Map<String, dynamic> json) => Expense(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        amountPaise: (json['amountPaise'] as num).toInt(),
        expenseDate: DateTime.parse(json['expenseDate'] as String),
        category: ExpenseCategory.fromString(json['category'] as String?),
        receiptUrl: json['receiptUrl'] as String?,
        notes: (json['notes'] as String?) ?? '',
        recordedByUid: (json['recordedByUid'] as String?) ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        amountPaise,
        expenseDate,
        category,
        receiptUrl,
        notes,
        recordedByUid,
        createdAt,
      ];
}
