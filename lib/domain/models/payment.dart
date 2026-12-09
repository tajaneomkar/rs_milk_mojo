import 'package:equatable/equatable.dart';
import 'enums.dart';

class Payment extends Equatable {
  const Payment({
    required this.id,
    required this.farmId,
    required this.customerId,
    required this.amountPaise,
    required this.paymentDate,
    required this.method,
    this.reference = '',
    this.notes = '',
    this.targetInvoiceId,
    required this.idempotencyKey,
    this.unallocatedCreditPaise = 0,
    this.reversed = false,
    this.reversalReason,
    this.reversedByUid,
    this.reversedAt,
    required this.recordedByUid,
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final String customerId;
  final int amountPaise;
  final DateTime paymentDate;
  final PaymentMethod method;
  final String reference;
  final String notes;
  final String? targetInvoiceId;
  final String idempotencyKey;
  /// Any portion of the payment beyond open balances stored as customer credit.
  final int unallocatedCreditPaise;
  final bool reversed;
  final String? reversalReason;
  final String? reversedByUid;
  final DateTime? reversedAt;
  final String recordedByUid;
  final DateTime createdAt;

  Payment copyWith({
    int? unallocatedCreditPaise,
    bool? reversed,
    String? reversalReason,
    String? reversedByUid,
    DateTime? reversedAt,
  }) =>
      Payment(
        id: id,
        farmId: farmId,
        customerId: customerId,
        amountPaise: amountPaise,
        paymentDate: paymentDate,
        method: method,
        reference: reference,
        notes: notes,
        targetInvoiceId: targetInvoiceId,
        idempotencyKey: idempotencyKey,
        unallocatedCreditPaise:
            unallocatedCreditPaise ?? this.unallocatedCreditPaise,
        reversed: reversed ?? this.reversed,
        reversalReason: reversalReason ?? this.reversalReason,
        reversedByUid: reversedByUid ?? this.reversedByUid,
        reversedAt: reversedAt ?? this.reversedAt,
        recordedByUid: recordedByUid,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'customerId': customerId,
        'amountPaise': amountPaise,
        'paymentDate': paymentDate.toIso8601String(),
        'method': method.value,
        'reference': reference,
        'notes': notes,
        'targetInvoiceId': targetInvoiceId,
        'idempotencyKey': idempotencyKey,
        'unallocatedCreditPaise': unallocatedCreditPaise,
        'reversed': reversed,
        'reversalReason': reversalReason,
        'reversedByUid': reversedByUid,
        'reversedAt': reversedAt?.toIso8601String(),
        'recordedByUid': recordedByUid,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Payment.fromJson(Map<String, dynamic> json) => Payment(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        customerId: json['customerId'] as String,
        amountPaise: (json['amountPaise'] as num).toInt(),
        paymentDate: DateTime.parse(json['paymentDate'] as String),
        method: PaymentMethod.fromString(json['method'] as String?),
        reference: (json['reference'] as String?) ?? '',
        notes: (json['notes'] as String?) ?? '',
        targetInvoiceId: json['targetInvoiceId'] as String?,
        idempotencyKey: (json['idempotencyKey'] as String?) ?? json['id'] as String,
        unallocatedCreditPaise:
            (json['unallocatedCreditPaise'] as num?)?.toInt() ?? 0,
        reversed: (json['reversed'] as bool?) ?? false,
        reversalReason: json['reversalReason'] as String?,
        reversedByUid: json['reversedByUid'] as String?,
        reversedAt: json['reversedAt'] is String
            ? DateTime.parse(json['reversedAt'] as String)
            : null,
        recordedByUid: (json['recordedByUid'] as String?) ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        customerId,
        amountPaise,
        paymentDate,
        method,
        reference,
        notes,
        targetInvoiceId,
        idempotencyKey,
        unallocatedCreditPaise,
        reversed,
        reversalReason,
        reversedByUid,
        reversedAt,
        recordedByUid,
        createdAt,
      ];
}

class PaymentAllocation extends Equatable {
  const PaymentAllocation({
    required this.id,
    required this.farmId,
    required this.paymentId,
    required this.customerId,
    this.invoiceId,
    this.adjustmentId,
    required this.amountPaise,
    this.reversed = false,
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final String paymentId;
  final String customerId;
  final String? invoiceId;
  final String? adjustmentId;
  final int amountPaise;
  final bool reversed;
  final DateTime createdAt;

  PaymentAllocation copyWith({bool? reversed}) => PaymentAllocation(
        id: id,
        farmId: farmId,
        paymentId: paymentId,
        customerId: customerId,
        invoiceId: invoiceId,
        adjustmentId: adjustmentId,
        amountPaise: amountPaise,
        reversed: reversed ?? this.reversed,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'paymentId': paymentId,
        'customerId': customerId,
        'invoiceId': invoiceId,
        'adjustmentId': adjustmentId,
        'amountPaise': amountPaise,
        'reversed': reversed,
        'createdAt': createdAt.toIso8601String(),
      };

  factory PaymentAllocation.fromJson(Map<String, dynamic> json) =>
      PaymentAllocation(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        paymentId: json['paymentId'] as String,
        customerId: json['customerId'] as String,
        invoiceId: json['invoiceId'] as String?,
        adjustmentId: json['adjustmentId'] as String?,
        amountPaise: (json['amountPaise'] as num).toInt(),
        reversed: (json['reversed'] as bool?) ?? false,
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        paymentId,
        customerId,
        invoiceId,
        adjustmentId,
        amountPaise,
        reversed,
        createdAt,
      ];
}
