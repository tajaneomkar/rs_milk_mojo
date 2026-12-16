import 'package:equatable/equatable.dart';

import '../../core/utils/dates.dart';
import 'enums.dart';

class Payment extends Equatable {
  const Payment({
    required this.id,
    required this.customerId,
    required this.amountPaise,
    required this.dateKey,
    required this.billMonth,
    required this.method,
    this.note = '',
    required this.createdAt,
  });

  final String id;
  final String customerId;
  final int amountPaise;

  /// Day the money was received (`yyyy-MM-dd`). Used for cash flow.
  final String dateKey;

  /// Bill month (`yyyy-MM`) this payment is counted against.
  final String billMonth;
  final PaymentMethod method;
  final String note;
  final DateTime createdAt;

  String get dateMonth => dateKey.substring(0, 7);
  DateTime get date => Dates.parse(dateKey);

  Payment copyWith({
    int? amountPaise,
    String? dateKey,
    PaymentMethod? method,
    String? note,
  }) => Payment(
    id: id,
    customerId: customerId,
    amountPaise: amountPaise ?? this.amountPaise,
    dateKey: dateKey ?? this.dateKey,
    billMonth: billMonth,
    method: method ?? this.method,
    note: note ?? this.note,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'customerId': customerId,
    'amountPaise': amountPaise,
    'date': dateKey,
    'dateMonth': dateMonth,
    'billMonth': billMonth,
    'method': method.name,
    'note': note,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Payment.fromJson(Map<String, dynamic> j) => Payment(
    id: j['id'] as String,
    customerId: j['customerId'] as String,
    amountPaise: (j['amountPaise'] as num).toInt(),
    dateKey: j['date'] as String,
    billMonth: j['billMonth'] as String,
    method: PaymentMethod.parse(j['method'] as String?),
    note: (j['note'] as String?) ?? '',
    createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
  );

  @override
  List<Object?> get props => [
    id,
    customerId,
    amountPaise,
    dateKey,
    billMonth,
    method,
    note,
    createdAt,
  ];
}
