import 'package:equatable/equatable.dart';

import '../../core/utils/dates.dart';
import 'enums.dart';

class Customer extends Equatable {
  const Customer({
    required this.id,
    required this.name,
    this.phone = '',
    required this.quantityMl,
    required this.ratePaise,
    required this.shift,
    required this.startDate,
    this.address = '',
    this.openingBalancePaise = 0,
    this.active = true,
    required this.createdAt,
  });

  final String id;
  final String name;

  /// 10 digit mobile number (optional).
  final String phone;

  /// Usual milk per delivery, in millilitres.
  final int quantityMl;

  /// Current rate per litre, in paise. Saved milk entries keep their own rate.
  final int ratePaise;
  final ShiftChoice shift;

  /// First day milk is delivered. Nothing exists for this customer before it.
  final DateTime startDate;
  final String address;

  /// Amount the customer already owed before [startDate] (optional, usually 0).
  final int openingBalancePaise;

  /// False when the customer has stopped taking milk. History is kept.
  final bool active;
  final DateTime createdAt;

  String get startDateKey => Dates.key(startDate);
  Month get startMonth => Month.of(startDate);

  /// Whether the customer may have milk on [date] (a `yyyy-MM-dd` key).
  bool startedBy(String dateKey) => dateKey.compareTo(startDateKey) >= 0;

  /// Whether the customer has any bill for [month].
  bool hasBillFor(Month month) => !month.isBefore(startMonth);

  Customer copyWith({
    String? name,
    String? phone,
    int? quantityMl,
    int? ratePaise,
    ShiftChoice? shift,
    DateTime? startDate,
    String? address,
    int? openingBalancePaise,
    bool? active,
  }) => Customer(
    id: id,
    name: name ?? this.name,
    phone: phone ?? this.phone,
    quantityMl: quantityMl ?? this.quantityMl,
    ratePaise: ratePaise ?? this.ratePaise,
    shift: shift ?? this.shift,
    startDate: startDate ?? this.startDate,
    address: address ?? this.address,
    openingBalancePaise: openingBalancePaise ?? this.openingBalancePaise,
    active: active ?? this.active,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'phone': phone,
    'quantityMl': quantityMl,
    'ratePaise': ratePaise,
    'shift': shift.name,
    'startDate': startDateKey,
    'startMonth': startMonth.key,
    'address': address,
    'openingBalancePaise': openingBalancePaise,
    'active': active,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Customer.fromJson(Map<String, dynamic> j) => Customer(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    phone: (j['phone'] as String?) ?? '',
    quantityMl: (j['quantityMl'] as num?)?.toInt() ?? 1000,
    ratePaise: (j['ratePaise'] as num?)?.toInt() ?? 6000,
    shift: ShiftChoice.parse(j['shift'] as String?),
    startDate: Dates.parse(j['startDate'] as String),
    address: (j['address'] as String?) ?? '',
    openingBalancePaise: (j['openingBalancePaise'] as num?)?.toInt() ?? 0,
    active: (j['active'] as bool?) ?? true,
    createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
  );

  @override
  List<Object?> get props => [
    id,
    name,
    phone,
    quantityMl,
    ratePaise,
    shift,
    startDate,
    address,
    openingBalancePaise,
    active,
    createdAt,
  ];
}
