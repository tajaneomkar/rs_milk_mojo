import 'package:equatable/equatable.dart';
import 'enums.dart';

class Customer extends Equatable {
  const Customer({
    required this.id,
    required this.farmId,
    required this.name,
    this.customerNumber = '',
    this.phone = '',
    this.whatsappNumber = '',
    this.address = '',
    this.route = '',
    this.notes = '',
    required this.defaultMorningMl,
    required this.defaultEveningMl,
    this.schedule = DeliverySchedule.both,
    required this.pricePerLitrePaise,
    this.billingDueDay,
    this.creditBalancePaise = 0,
    this.archived = false,
    required this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String farmId;
  final String name;
  final String customerNumber;
  final String phone;
  final String whatsappNumber;
  final String address;
  final String route;
  final String notes;
  final int defaultMorningMl;
  final int defaultEveningMl;
  final DeliverySchedule schedule;
  final int pricePerLitrePaise;
  final int? billingDueDay;
  final int creditBalancePaise;
  final bool archived;
  final DateTime createdAt;
  final DateTime? updatedAt;

  int defaultQuantityForShift(MilkShift shift) {
    if (!schedule.includesShift(shift)) return 0;
    return shift == MilkShift.morning ? defaultMorningMl : defaultEveningMl;
  }

  String get effectiveWhatsAppNumber =>
      whatsappNumber.trim().isNotEmpty ? whatsappNumber.trim() : phone.trim();

  Customer copyWith({
    String? name,
    String? customerNumber,
    String? phone,
    String? whatsappNumber,
    String? address,
    String? route,
    String? notes,
    int? defaultMorningMl,
    int? defaultEveningMl,
    DeliverySchedule? schedule,
    int? pricePerLitrePaise,
    int? billingDueDay,
    bool clearBillingDueDay = false,
    int? creditBalancePaise,
    bool? archived,
    DateTime? updatedAt,
  }) {
    return Customer(
      id: id,
      farmId: farmId,
      name: name ?? this.name,
      customerNumber: customerNumber ?? this.customerNumber,
      phone: phone ?? this.phone,
      whatsappNumber: whatsappNumber ?? this.whatsappNumber,
      address: address ?? this.address,
      route: route ?? this.route,
      notes: notes ?? this.notes,
      defaultMorningMl: defaultMorningMl ?? this.defaultMorningMl,
      defaultEveningMl: defaultEveningMl ?? this.defaultEveningMl,
      schedule: schedule ?? this.schedule,
      pricePerLitrePaise: pricePerLitrePaise ?? this.pricePerLitrePaise,
      billingDueDay:
          clearBillingDueDay ? null : (billingDueDay ?? this.billingDueDay),
      creditBalancePaise: creditBalancePaise ?? this.creditBalancePaise,
      archived: archived ?? this.archived,
      createdAt: createdAt,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'name': name,
        'customerNumber': customerNumber,
        'phone': phone,
        'whatsappNumber': whatsappNumber,
        'address': address,
        'route': route,
        'notes': notes,
        'defaultMorningMl': defaultMorningMl,
        'defaultEveningMl': defaultEveningMl,
        'schedule': schedule.value,
        'pricePerLitrePaise': pricePerLitrePaise,
        'billingDueDay': billingDueDay,
        'creditBalancePaise': creditBalancePaise,
        'archived': archived,
        'createdAt': createdAt.toIso8601String(),
        'updatedAt': updatedAt?.toIso8601String(),
      };

  factory Customer.fromJson(Map<String, dynamic> json) => Customer(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        name: json['name'] as String,
        customerNumber: (json['customerNumber'] as String?) ?? '',
        phone: (json['phone'] as String?) ?? '',
        whatsappNumber: (json['whatsappNumber'] as String?) ?? '',
        address: (json['address'] as String?) ?? '',
        route: (json['route'] as String?) ?? '',
        notes: (json['notes'] as String?) ?? '',
        defaultMorningMl: (json['defaultMorningMl'] as num?)?.toInt() ?? 0,
        defaultEveningMl: (json['defaultEveningMl'] as num?)?.toInt() ?? 0,
        schedule: DeliverySchedule.fromString(json['schedule'] as String?),
        pricePerLitrePaise:
            (json['pricePerLitrePaise'] as num?)?.toInt() ?? 6500,
        billingDueDay: (json['billingDueDay'] as num?)?.toInt(),
        creditBalancePaise: (json['creditBalancePaise'] as num?)?.toInt() ?? 0,
        archived: (json['archived'] as bool?) ?? false,
        createdAt: json['createdAt'] is String
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
        updatedAt: json['updatedAt'] is String
            ? DateTime.parse(json['updatedAt'] as String)
            : null,
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        name,
        customerNumber,
        phone,
        whatsappNumber,
        address,
        route,
        notes,
        defaultMorningMl,
        defaultEveningMl,
        schedule,
        pricePerLitrePaise,
        billingDueDay,
        creditBalancePaise,
        archived,
        createdAt,
        updatedAt,
      ];
}

/// Ledger adjustment (e.g., opening balance, manual fee, or advance credit entry).
class LedgerAdjustment extends Equatable {
  const LedgerAdjustment({
    required this.id,
    required this.farmId,
    required this.customerId,
    required this.amountPaise,
    required this.remainingPaise,
    required this.effectiveDate,
    required this.periodKey,
    required this.reason,
    required this.kind,
    required this.createdByUid,
    required this.createdAt,
    this.sourcePaymentId,
    this.reversed = false,
  });

  final String id;
  final String farmId;
  final String customerId;
  /// Positive = amount owed by customer; negative = credit granted to customer.
  final int amountPaise;
  /// Unsettled portion in integer paise (for positive debit adjustments).
  final int remainingPaise;
  final DateTime effectiveDate;
  final String periodKey;
  final String reason;
  /// opening_balance | manual_adjustment | advance_credit
  final String kind;
  final String createdByUid;
  final DateTime createdAt;
  final String? sourcePaymentId;
  final bool reversed;

  LedgerAdjustment copyWith({
    int? remainingPaise,
    bool? reversed,
  }) =>
      LedgerAdjustment(
        id: id,
        farmId: farmId,
        customerId: customerId,
        amountPaise: amountPaise,
        remainingPaise: remainingPaise ?? this.remainingPaise,
        effectiveDate: effectiveDate,
        periodKey: periodKey,
        reason: reason,
        kind: kind,
        createdByUid: createdByUid,
        createdAt: createdAt,
        sourcePaymentId: sourcePaymentId,
        reversed: reversed ?? this.reversed,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'customerId': customerId,
        'amountPaise': amountPaise,
        'remainingPaise': remainingPaise,
        'effectiveDate': effectiveDate.toIso8601String(),
        'periodKey': periodKey,
        'reason': reason,
        'kind': kind,
        'createdByUid': createdByUid,
        'createdAt': createdAt.toIso8601String(),
        'sourcePaymentId': sourcePaymentId,
        'reversed': reversed,
      };

  factory LedgerAdjustment.fromJson(Map<String, dynamic> json) =>
      LedgerAdjustment(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        customerId: json['customerId'] as String,
        amountPaise: (json['amountPaise'] as num).toInt(),
        remainingPaise: (json['remainingPaise'] as num?)?.toInt() ?? 0,
        effectiveDate: DateTime.parse(json['effectiveDate'] as String),
        periodKey: json['periodKey'] as String,
        reason: (json['reason'] as String?) ?? '',
        kind: (json['kind'] as String?) ?? 'opening_balance',
        createdByUid: (json['createdByUid'] as String?) ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
        sourcePaymentId: json['sourcePaymentId'] as String?,
        reversed: (json['reversed'] as bool?) ?? false,
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        customerId,
        amountPaise,
        remainingPaise,
        effectiveDate,
        periodKey,
        reason,
        kind,
        createdByUid,
        createdAt,
        sourcePaymentId,
        reversed,
      ];
}
