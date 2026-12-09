import 'package:equatable/equatable.dart';
import 'enums.dart';

class AuditEvent extends Equatable {
  const AuditEvent({
    required this.id,
    required this.farmId,
    required this.action,
    required this.entityType,
    required this.entityId,
    required this.actorUid,
    required this.summary,
    this.metadata = const {},
    required this.createdAt,
  });

  final String id;
  final String farmId;
  final String action;
  final String entityType;
  final String entityId;
  final String actorUid;
  final String summary;
  final Map<String, dynamic> metadata;
  final DateTime createdAt;

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'action': action,
        'entityType': entityType,
        'entityId': entityId,
        'actorUid': actorUid,
        'summary': summary,
        'metadata': metadata,
        'createdAt': createdAt.toIso8601String(),
      };

  factory AuditEvent.fromJson(Map<String, dynamic> json) => AuditEvent(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        action: json['action'] as String,
        entityType: json['entityType'] as String,
        entityId: json['entityId'] as String,
        actorUid: (json['actorUid'] as String?) ?? '',
        summary: (json['summary'] as String?) ?? '',
        metadata: json['metadata'] is Map
            ? Map<String, dynamic>.from(json['metadata'] as Map)
            : const {},
        createdAt: DateTime.parse(json['createdAt'] as String),
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        action,
        entityType,
        entityId,
        actorUid,
        summary,
        metadata,
        createdAt,
      ];
}

class SyncQueueItem extends Equatable {
  const SyncQueueItem({
    required this.id,
    required this.farmId,
    required this.kind, // 'production' | 'delivery'
    required this.recordId,
    required this.payload,
    required this.baseVersion,
    required this.state,
    this.errorMessage,
    required this.queuedAt,
  });

  final String id;
  final String farmId;
  final String kind;
  final String recordId;
  final Map<String, dynamic> payload;
  final int baseVersion;
  final SyncRecordState state;
  final String? errorMessage;
  final DateTime queuedAt;

  SyncQueueItem copyWith({
    SyncRecordState? state,
    String? errorMessage,
  }) =>
      SyncQueueItem(
        id: id,
        farmId: farmId,
        kind: kind,
        recordId: recordId,
        payload: payload,
        baseVersion: baseVersion,
        state: state ?? this.state,
        errorMessage: errorMessage,
        queuedAt: queuedAt,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'farmId': farmId,
        'kind': kind,
        'recordId': recordId,
        'payload': payload,
        'baseVersion': baseVersion,
        'state': state.value,
        'errorMessage': errorMessage,
        'queuedAt': queuedAt.toIso8601String(),
      };

  factory SyncQueueItem.fromJson(Map<String, dynamic> json) => SyncQueueItem(
        id: json['id'] as String,
        farmId: json['farmId'] as String,
        kind: json['kind'] as String,
        recordId: json['recordId'] as String,
        payload: Map<String, dynamic>.from(json['payload'] as Map),
        baseVersion: (json['baseVersion'] as num?)?.toInt() ?? 1,
        state: SyncRecordState.fromString(json['state'] as String?),
        errorMessage: json['errorMessage'] as String?,
        queuedAt: DateTime.parse(json['queuedAt'] as String),
      );

  @override
  List<Object?> get props => [
        id,
        farmId,
        kind,
        recordId,
        payload,
        baseVersion,
        state,
        errorMessage,
        queuedAt,
      ];
}

class SyncStatusSummary extends Equatable {
  const SyncStatusSummary({
    this.pendingCount = 0,
    this.failedCount = 0,
    this.lastSyncedAt,
    this.isOnline = true,
  });

  final int pendingCount;
  final int failedCount;
  final DateTime? lastSyncedAt;
  final bool isOnline;

  bool get hasPendingOrFailed => pendingCount > 0 || failedCount > 0;

  @override
  List<Object?> get props => [pendingCount, failedCount, lastSyncedAt, isOnline];
}
