import 'package:equatable/equatable.dart';
import '../../core/utils/dairy_math.dart';
import 'enums.dart';

class CustomerDelivery extends Equatable {
  const CustomerDelivery({
    required this.id,
    required this.farmId,
    required this.customerId,
    required this.dateKey,
    required this.shift,
    required this.expectedMl,
    required this.quantityMl,
    required this.ratePerLitrePaise,
    required this.status,
    this.notes = '',
    this.billedInvoiceId,
    required this.recordedByUid,
    required this.updatedAt,
    this.version = 1,
    this.syncState = SyncRecordState.synced,
    this.syncError,
  });

  /// Deterministic ID `${customerId}_${dateKey}_${shift.value}` prevents duplicates
  /// for the same customer, date, and shift.
  final String id;
  final String farmId;
  final String customerId;
  final String dateKey; // YYYY-MM-DD
  final MilkShift shift;
  final int expectedMl;
  final int quantityMl;
  /// Snapshot of rate per litre at delivery time; preserved across future price changes.
  final int ratePerLitrePaise;
  final DeliveryStatus status;
  final String notes;
  final String? billedInvoiceId;
  final String recordedByUid;
  final DateTime updatedAt;
  final int version;
  final SyncRecordState syncState;
  final String? syncError;

  static String makeId(String customerId, String dateKey, MilkShift shift) =>
      '${customerId}_${dateKey}_${shift.value}';

  String get periodKey => dateKey.substring(0, 7);

  int get lineChargePaise => status.isBillable
      ? DairyMath.lineChargePaise(
          millilitres: quantityMl,
          ratePerLitrePaise: ratePerLitrePaise,
        )
      : 0;

  bool get isLockedByBilling => billedInvoiceId != null;

  CustomerDelivery copyWith({
    int? expectedMl,
    int? quantityMl,
    int? ratePerLitrePaise,
    DeliveryStatus? status,
    String? notes,
    String? billedInvoiceId,
    bool clearBilledInvoiceId = false,
    String? recordedByUid,
    DateTime? updatedAt,
    int? version,
    SyncRecordState? syncState,
    String? syncError,
  }) {
    return CustomerDelivery(
      id: id,
      farmId: farmId,
      customerId: customerId,
      dateKey: dateKey,
      shift: shift,
      expectedMl: expectedMl ?? this.expectedMl,
      quantityMl: quantityMl ?? this.quantityMl,
      ratePerLitrePaise: ratePerLitrePaise ?? this.ratePerLitrePaise,
      status: status ?? this.status,
      notes: notes ?? this.notes,
      billedInvoiceId: clearBilledInvoiceId
          ? null
          : (billedInvoiceId ?? this.billedInvoiceId),
      recordedByUid: recordedByUid ?? this.recordedByUid,
      updatedAt: updatedAt ?? this.updatedAt,
      version: version ?? this.version,
      syncState: syncState ?? this.syncState,
      syncError: syncError,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'customerId': customerId,
        'dateKey': dateKey,
        'shift': shift.value,
        'expectedMl': expectedMl,
        'quantityMl': quantityMl,
        'ratePerLitrePaise': ratePerLitrePaise,
        'status': status.value,
        'notes': notes,
        'billedInvoiceId': billedInvoiceId,
        'recordedByUid': recordedByUid,
        'updatedAt': updatedAt.toIso8601String(),
        'version': version,
        'syncState': syncState.value,
        'syncError': syncError,
      };

  factory CustomerDelivery.fromJson(Map<String, dynamic> json) =>
      CustomerDelivery(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        customerId: json['customerId'] as String,
        dateKey: json['dateKey'] as String,
        shift: MilkShift.fromString(json['shift'] as String?),
        expectedMl: (json['expectedMl'] as num?)?.toInt() ?? 0,
        quantityMl: (json['quantityMl'] as num?)?.toInt() ?? 0,
        ratePerLitrePaise:
            (json['ratePerLitrePaise'] as num?)?.toInt() ?? 6500,
        status: DeliveryStatus.fromString(json['status'] as String?),
        notes: (json['notes'] as String?) ?? '',
        billedInvoiceId: json['billedInvoiceId'] as String?,
        recordedByUid: (json['recordedByUid'] as String?) ?? '',
        updatedAt: json['updatedAt'] is String
            ? DateTime.parse(json['updatedAt'] as String)
            : DateTime.now(),
        version: (json['version'] as num?)?.toInt() ?? 1,
        syncState: SyncRecordState.fromString(json['syncState'] as String?),
        syncError: json['syncError'] as String?,
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        customerId,
        dateKey,
        shift,
        expectedMl,
        quantityMl,
        ratePerLitrePaise,
        status,
        notes,
        billedInvoiceId,
        recordedByUid,
        updatedAt,
        version,
        syncState,
        syncError,
      ];
}
