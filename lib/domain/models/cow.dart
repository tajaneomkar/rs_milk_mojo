import 'package:equatable/equatable.dart';
import 'enums.dart';

class Cow extends Equatable {
  const Cow({
    required this.id,
    required this.farmId,
    required this.earTag,
    required this.name,
    this.breed = '',
    this.status = CowStatus.lactating,
    this.notes = '',
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final String earTag;
  final String name;
  final String breed;
  final CowStatus status;
  final String notes;
  final DateTime createdAt;

  Cow copyWith({
    String? earTag,
    String? name,
    String? breed,
    CowStatus? status,
    String? notes,
  }) =>
      Cow(
        id: id,
        farmId: farmId,
        earTag: earTag ?? this.earTag,
        name: name ?? this.name,
        breed: breed ?? this.breed,
        status: status ?? this.status,
        notes: notes ?? this.notes,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'earTag': earTag,
        'name': name,
        'breed': breed,
        'status': status.value,
        'notes': notes,
        'createdAt': createdAt.toIso8601String(),
      };

  factory Cow.fromJson(Map<String, dynamic> json) => Cow(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        earTag: json['earTag'] as String,
        name: json['name'] as String,
        breed: (json['breed'] as String?) ?? '',
        status: CowStatus.fromString(json['status'] as String?),
        notes: (json['notes'] as String?) ?? '',
        createdAt: json['createdAt'] is String
            ? DateTime.parse(json['createdAt'] as String)
            : DateTime.now(),
      );

  @override
  List<Object?> get props => [id, farmId, earTag, name, breed, status, notes, createdAt];
}

class MilkProductionEntry extends Equatable {
  const MilkProductionEntry({
    required this.id,
    required this.farmId,
    required this.cowId,
    required this.dateKey,
    required this.shift,
    required this.quantityMl,
    this.notes = '',
    required this.recordedByUid,
    required this.updatedAt,
    this.syncState = SyncRecordState.synced,
    this.syncError,
  });

  /// Deterministic ID `${cowId}_${dateKey}_${shift.value}` prevents duplicates.
  final String id;
  final String farmId;
  final String cowId;
  final String dateKey; // YYYY-MM-DD
  final MilkShift shift;
  final int quantityMl;
  final String notes;
  final String recordedByUid;
  final DateTime updatedAt;
  final SyncRecordState syncState;
  final String? syncError;

  static String makeId(String cowId, String dateKey, MilkShift shift) =>
      '${cowId}_${dateKey}_${shift.value}';

  MilkProductionEntry copyWith({
    int? quantityMl,
    String? notes,
    String? recordedByUid,
    DateTime? updatedAt,
    SyncRecordState? syncState,
    String? syncError,
  }) =>
      MilkProductionEntry(
        id: id,
        farmId: farmId,
        cowId: cowId,
        dateKey: dateKey,
        shift: shift,
        quantityMl: quantityMl ?? this.quantityMl,
        notes: notes ?? this.notes,
        recordedByUid: recordedByUid ?? this.recordedByUid,
        updatedAt: updatedAt ?? this.updatedAt,
        syncState: syncState ?? this.syncState,
        syncError: syncError,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'cowId': cowId,
        'dateKey': dateKey,
        'shift': shift.value,
        'quantityMl': quantityMl,
        'notes': notes,
        'recordedByUid': recordedByUid,
        'updatedAt': updatedAt.toIso8601String(),
        'syncState': syncState.value,
        'syncError': syncError,
      };

  factory MilkProductionEntry.fromJson(Map<String, dynamic> json) =>
      MilkProductionEntry(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        cowId: json['cowId'] as String,
        dateKey: json['dateKey'] as String,
        shift: MilkShift.fromString(json['shift'] as String?),
        quantityMl: (json['quantityMl'] as num).toInt(),
        notes: (json['notes'] as String?) ?? '',
        recordedByUid: (json['recordedByUid'] as String?) ?? '',
        updatedAt: json['updatedAt'] is String
            ? DateTime.parse(json['updatedAt'] as String)
            : DateTime.now(),
        syncState: SyncRecordState.fromString(json['syncState'] as String?),
        syncError: json['syncError'] as String?,
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        cowId,
        dateKey,
        shift,
        quantityMl,
        notes,
        recordedByUid,
        updatedAt,
        syncState,
        syncError,
      ];
}

class HerdEvent extends Equatable {
  const HerdEvent({
    required this.id,
    required this.farmId,
    required this.cowId,
    required this.type,
    required this.eventDate,
    this.followUpDate,
    this.notes = '',
    this.completed = false,
    required this.createdByUid,
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final String cowId;
  final HerdEventType type;
  final DateTime eventDate;
  final DateTime? followUpDate;
  final String notes;
  final bool completed;
  final String createdByUid;
  final DateTime createdAt;

  HerdEvent copyWith({
    bool? completed,
    String? notes,
    DateTime? followUpDate,
  }) =>
      HerdEvent(
        id: id,
        farmId: farmId,
        cowId: cowId,
        type: type,
        eventDate: eventDate,
        followUpDate: followUpDate ?? this.followUpDate,
        notes: notes ?? this.notes,
        completed: completed ?? this.completed,
        createdByUid: createdByUid,
        createdAt: createdAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'cowId': cowId,
        'type': type.value,
        'eventDate': eventDate.toIso8601String(),
        'followUpDate': followUpDate?.toIso8601String(),
        'notes': notes,
        'completed': completed,
        'createdByUid': createdByUid,
        'createdAt': createdAt.toIso8601String(),
      };

  factory HerdEvent.fromJson(Map<String, dynamic> json) => HerdEvent(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        cowId: json['cowId'] as String,
        type: HerdEventType.fromString(json['type'] as String?),
        eventDate: DateTime.parse(json['eventDate'] as String),
        followUpDate: json['followUpDate'] is String
            ? DateTime.parse(json['followUpDate'] as String)
            : null,
        notes: (json['notes'] as String?) ?? '',
        completed: (json['completed'] as bool?) ?? false,
        createdByUid: (json['createdByUid'] as String?) ?? '',
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        cowId,
        type,
        eventDate,
        followUpDate,
        notes,
        completed,
        createdByUid,
        createdAt,
      ];
}
