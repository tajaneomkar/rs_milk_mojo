import 'package:equatable/equatable.dart';
import 'enums.dart';

class InvoiceLineItem extends Equatable {
  const InvoiceLineItem({
    required this.dateKey,
    required this.shift,
    required this.quantityMl,
    required this.ratePerLitrePaise,
    required this.amountPaise,
    required this.deliveryId,
  });

  final String dateKey;
  final MilkShift shift;
  final int quantityMl;
  final int ratePerLitrePaise;
  final int amountPaise;
  final String deliveryId;

  Map<String, dynamic> toJson() => {
        'dateKey': dateKey,
        'shift': shift.value,
        'quantityMl': quantityMl,
        'ratePerLitrePaise': ratePerLitrePaise,
        'amountPaise': amountPaise,
        'deliveryId': deliveryId,
      };

  factory InvoiceLineItem.fromJson(Map<String, dynamic> json) =>
      InvoiceLineItem(
        dateKey: json['dateKey'] as String,
        shift: MilkShift.fromString(json['shift'] as String?),
        quantityMl: (json['quantityMl'] as num).toInt(),
        ratePerLitrePaise: (json['ratePerLitrePaise'] as num).toInt(),
        amountPaise: (json['amountPaise'] as num).toInt(),
        deliveryId: (json['deliveryId'] as String?) ?? '',
      );

  @override
  List<Object?> get props =>
      [dateKey, shift, quantityMl, ratePerLitrePaise, amountPaise, deliveryId];
}

class PreviousBillRef extends Equatable {
  const PreviousBillRef({
    required this.invoiceId,
    required this.invoiceNumber,
    required this.periodKey,
    required this.outstandingPaise,
  });

  final String invoiceId;
  final String invoiceNumber;
  final String periodKey;
  final int outstandingPaise;

  Map<String, dynamic> toJson() => {
        'invoiceId': invoiceId,
        'invoiceNumber': invoiceNumber,
        'periodKey': periodKey,
        'outstandingPaise': outstandingPaise,
      };

  factory PreviousBillRef.fromJson(Map<String, dynamic> json) =>
      PreviousBillRef(
        invoiceId: json['invoiceId'] as String,
        invoiceNumber: json['invoiceNumber'] as String,
        periodKey: json['periodKey'] as String,
        outstandingPaise: (json['outstandingPaise'] as num).toInt(),
      );

  @override
  List<Object?> get props => [invoiceId, invoiceNumber, periodKey, outstandingPaise];
}

class InvoiceCorrection extends Equatable {
  const InvoiceCorrection({
    required this.reason,
    required this.correctedByUid,
    required this.correctedAt,
    required this.previousNewChargesPaise,
    required this.updatedNewChargesPaise,
    required this.previousTotalMl,
    required this.updatedTotalMl,
  });

  final String reason;
  final String correctedByUid;
  final DateTime correctedAt;
  final int previousNewChargesPaise;
  final int updatedNewChargesPaise;
  final int previousTotalMl;
  final int updatedTotalMl;

  Map<String, dynamic> toJson() => {
        'reason': reason,
        'correctedByUid': correctedByUid,
        'correctedAt': correctedAt.toIso8601String(),
        'previousNewChargesPaise': previousNewChargesPaise,
        'updatedNewChargesPaise': updatedNewChargesPaise,
        'previousTotalMl': previousTotalMl,
        'updatedTotalMl': updatedTotalMl,
      };

  factory InvoiceCorrection.fromJson(Map<String, dynamic> json) =>
      InvoiceCorrection(
        reason: json['reason'] as String,
        correctedByUid: json['correctedByUid'] as String,
        correctedAt: DateTime.parse(json['correctedAt'] as String),
        previousNewChargesPaise:
            (json['previousNewChargesPaise'] as num).toInt(),
        updatedNewChargesPaise:
            (json['updatedNewChargesPaise'] as num).toInt(),
        previousTotalMl: (json['previousTotalMl'] as num).toInt(),
        updatedTotalMl: (json['updatedTotalMl'] as num).toInt(),
      );

  @override
  List<Object?> get props => [
        reason,
        correctedByUid,
        correctedAt,
        previousNewChargesPaise,
        updatedNewChargesPaise,
        previousTotalMl,
        updatedTotalMl,
      ];
}

class MonthlyInvoice extends Equatable {
  const MonthlyInvoice({
    required this.id,
    required this.farmId,
    required this.customerId,
    required this.customerNameSnapshot,
    required this.periodKey,
    required this.invoiceNumber,
    required this.issueDate,
    required this.dueDate,
    required this.totalLitresMl,
    required this.newMilkChargesPaise,
    required this.adjustmentsPaise,
    required this.previousBalanceSnapshotPaise,
    required this.snapshotTotalDuePaise,
    required this.paidPaise,
    required this.status,
    required this.lineItems,
    required this.previousBillsSnapshot,
    this.revision = 1,
    this.originalSnapshotJson,
    this.correctionHistory = const [],
    this.finalizedByUid = '',
    this.finalizedAt,
  });

  /// Deterministic ID `${customerId}_${periodKey}` guarantees at most one active invoice per customer & period.
  final String id;
  final String farmId;
  final String customerId;
  final String customerNameSnapshot;
  final String periodKey; // YYYY-MM
  final String invoiceNumber;
  final DateTime issueDate;
  final DateTime dueDate;
  final int totalLitresMl;
  final int newMilkChargesPaise;
  final int adjustmentsPaise;
  /// Snapshot at issue time of unpaid earlier invoices/adjustments (never re-billed as new debt).
  final int previousBalanceSnapshotPaise;
  final int snapshotTotalDuePaise;
  /// Sum of non-reversed payment allocations & credits applied to THIS invoice's own charges.
  final int paidPaise;
  final InvoiceStatus status;
  final List<InvoiceLineItem> lineItems;
  final List<PreviousBillRef> previousBillsSnapshot;
  final int revision;
  /// Preserves the exact original finalized invoice record if corrected later.
  final Map<String, dynamic>? originalSnapshotJson;
  final List<InvoiceCorrection> correctionHistory;
  final String finalizedByUid;
  final DateTime? finalizedAt;

  static String makeId(String customerId, String periodKey) =>
      '${customerId}_$periodKey';

  int get netCurrentChargesPaise => newMilkChargesPaise + adjustmentsPaise;

  /// Remaining unpaid balance on THIS invoice's own charges.
  int get remainingPaise {
    final rem = netCurrentChargesPaise - paidPaise;
    return rem < 0 ? 0 : rem;
  }

  InvoiceStatus effectiveStatus(DateTime now) {
    if (status == InvoiceStatus.draft) return InvoiceStatus.draft;
    if (remainingPaise <= 0) return InvoiceStatus.paid;
    final today = DateTime(now.year, now.month, now.day);
    final dueDay = DateTime(dueDate.year, dueDate.month, dueDate.day);
    if (today.isAfter(dueDay)) return InvoiceStatus.overdue;
    if (paidPaise > 0) return InvoiceStatus.partiallyPaid;
    return InvoiceStatus.unpaid;
  }

  MonthlyInvoice copyWith({
    String? customerNameSnapshot,
    DateTime? issueDate,
    DateTime? dueDate,
    int? totalLitresMl,
    int? newMilkChargesPaise,
    int? adjustmentsPaise,
    int? previousBalanceSnapshotPaise,
    int? snapshotTotalDuePaise,
    int? paidPaise,
    InvoiceStatus? status,
    List<InvoiceLineItem>? lineItems,
    List<PreviousBillRef>? previousBillsSnapshot,
    int? revision,
    Map<String, dynamic>? originalSnapshotJson,
    List<InvoiceCorrection>? correctionHistory,
    String? finalizedByUid,
    DateTime? finalizedAt,
  }) {
    return MonthlyInvoice(
      id: id,
      farmId: farmId,
      customerId: customerId,
      customerNameSnapshot: customerNameSnapshot ?? this.customerNameSnapshot,
      periodKey: periodKey,
      invoiceNumber: invoiceNumber,
      issueDate: issueDate ?? this.issueDate,
      dueDate: dueDate ?? this.dueDate,
      totalLitresMl: totalLitresMl ?? this.totalLitresMl,
      newMilkChargesPaise: newMilkChargesPaise ?? this.newMilkChargesPaise,
      adjustmentsPaise: adjustmentsPaise ?? this.adjustmentsPaise,
      previousBalanceSnapshotPaise:
          previousBalanceSnapshotPaise ?? this.previousBalanceSnapshotPaise,
      snapshotTotalDuePaise:
          snapshotTotalDuePaise ?? this.snapshotTotalDuePaise,
      paidPaise: paidPaise ?? this.paidPaise,
      status: status ?? this.status,
      lineItems: lineItems ?? this.lineItems,
      previousBillsSnapshot:
          previousBillsSnapshot ?? this.previousBillsSnapshot,
      revision: revision ?? this.revision,
      originalSnapshotJson: originalSnapshotJson ?? this.originalSnapshotJson,
      correctionHistory: correctionHistory ?? this.correctionHistory,
      finalizedByUid: finalizedByUid ?? this.finalizedByUid,
      finalizedAt: finalizedAt ?? this.finalizedAt,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'customerId': customerId,
        'customerNameSnapshot': customerNameSnapshot,
        'periodKey': periodKey,
        'invoiceNumber': invoiceNumber,
        'issueDate': issueDate.toIso8601String(),
        'dueDate': dueDate.toIso8601String(),
        'totalLitresMl': totalLitresMl,
        'newMilkChargesPaise': newMilkChargesPaise,
        'adjustmentsPaise': adjustmentsPaise,
        'previousBalanceSnapshotPaise': previousBalanceSnapshotPaise,
        'snapshotTotalDuePaise': snapshotTotalDuePaise,
        'paidPaise': paidPaise,
        'status': status.value,
        'lineItems': lineItems.map((e) => e.toJson()).toList(),
        'previousBillsSnapshot':
            previousBillsSnapshot.map((e) => e.toJson()).toList(),
        'revision': revision,
        'originalSnapshotJson': originalSnapshotJson,
        'correctionHistory': correctionHistory.map((e) => e.toJson()).toList(),
        'finalizedByUid': finalizedByUid,
        'finalizedAt': finalizedAt?.toIso8601String(),
      };

  factory MonthlyInvoice.fromJson(Map<String, dynamic> json) => MonthlyInvoice(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        customerId: json['customerId'] as String,
        customerNameSnapshot:
            (json['customerNameSnapshot'] as String?) ?? 'Customer',
        periodKey: json['periodKey'] as String,
        invoiceNumber: json['invoiceNumber'] as String,
        issueDate: DateTime.parse(json['issueDate'] as String),
        dueDate: DateTime.parse(json['dueDate'] as String),
        totalLitresMl: (json['totalLitresMl'] as num).toInt(),
        newMilkChargesPaise: (json['newMilkChargesPaise'] as num).toInt(),
        adjustmentsPaise: (json['adjustmentsPaise'] as num?)?.toInt() ?? 0,
        previousBalanceSnapshotPaise:
            (json['previousBalanceSnapshotPaise'] as num?)?.toInt() ?? 0,
        snapshotTotalDuePaise:
            (json['snapshotTotalDuePaise'] as num?)?.toInt() ?? 0,
        paidPaise: (json['paidPaise'] as num?)?.toInt() ?? 0,
        status: InvoiceStatus.fromString(json['status'] as String?),
        lineItems: ((json['lineItems'] as List?) ?? const [])
            .map((e) => InvoiceLineItem.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        previousBillsSnapshot: ((json['previousBillsSnapshot'] as List?) ?? const [])
            .map((e) => PreviousBillRef.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        revision: (json['revision'] as num?)?.toInt() ?? 1,
        originalSnapshotJson: json['originalSnapshotJson'] is Map
            ? Map<String, dynamic>.from(json['originalSnapshotJson'] as Map)
            : null,
        correctionHistory: ((json['correctionHistory'] as List?) ?? const [])
            .map((e) => InvoiceCorrection.fromJson(Map<String, dynamic>.from(e as Map)))
            .toList(),
        finalizedByUid: (json['finalizedByUid'] as String?) ?? '',
        finalizedAt: json['finalizedAt'] is String
            ? DateTime.parse(json['finalizedAt'] as String)
            : null,
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        customerId,
        customerNameSnapshot,
        periodKey,
        invoiceNumber,
        issueDate,
        dueDate,
        totalLitresMl,
        newMilkChargesPaise,
        adjustmentsPaise,
        previousBalanceSnapshotPaise,
        snapshotTotalDuePaise,
        paidPaise,
        status,
        lineItems,
        previousBillsSnapshot,
        revision,
        originalSnapshotJson,
        correctionHistory,
        finalizedByUid,
        finalizedAt,
      ];
}
