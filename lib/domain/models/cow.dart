import 'package:equatable/equatable.dart';

import '../../core/utils/dates.dart';

class Cow extends Equatable {
  const Cow({
    required this.id,
    required this.name,
    this.breed = '',
    this.purchaseDate,
    this.purchasePaise,
    this.notes = '',
    this.photoRef,
    this.active = true,
    required this.createdAt,
  });

  final String id;

  /// Name or identification number, e.g. "Gauri" or "Tag 12".
  final String name;
  final String breed;
  final DateTime? purchaseDate;
  final int? purchasePaise;
  final String notes;

  /// Where the photo is kept (storage path or local key). Null = no photo.
  final String? photoRef;

  /// False when the cow was sold or removed. Its expenses are kept.
  final bool active;
  final DateTime createdAt;

  Cow copyWith({
    String? name,
    String? breed,
    DateTime? purchaseDate,
    bool clearPurchaseDate = false,
    int? purchasePaise,
    bool clearPurchasePaise = false,
    String? notes,
    String? photoRef,
    bool? active,
  }) => Cow(
    id: id,
    name: name ?? this.name,
    breed: breed ?? this.breed,
    purchaseDate: clearPurchaseDate
        ? null
        : (purchaseDate ?? this.purchaseDate),
    purchasePaise: clearPurchasePaise
        ? null
        : (purchasePaise ?? this.purchasePaise),
    notes: notes ?? this.notes,
    photoRef: photoRef ?? this.photoRef,
    active: active ?? this.active,
    createdAt: createdAt,
  );

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'breed': breed,
    'purchaseDate': purchaseDate == null ? null : Dates.key(purchaseDate!),
    'purchasePaise': purchasePaise,
    'notes': notes,
    'photoRef': photoRef,
    'active': active,
    'createdAt': createdAt.toIso8601String(),
  };

  factory Cow.fromJson(Map<String, dynamic> j) => Cow(
    id: j['id'] as String,
    name: (j['name'] as String?) ?? '',
    breed: (j['breed'] as String?) ?? '',
    purchaseDate: j['purchaseDate'] is String
        ? Dates.parse(j['purchaseDate'] as String)
        : null,
    purchasePaise: (j['purchasePaise'] as num?)?.toInt(),
    notes: (j['notes'] as String?) ?? '',
    photoRef: j['photoRef'] as String?,
    active: (j['active'] as bool?) ?? true,
    createdAt: DateTime.tryParse('${j['createdAt']}') ?? DateTime.now(),
  );

  @override
  List<Object?> get props => [
    id,
    name,
    breed,
    purchaseDate,
    purchasePaise,
    notes,
    photoRef,
    active,
    createdAt,
  ];
}
