import 'dart:convert';
import 'dart:typed_data';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../core/errors/exceptions.dart';
import '../../core/utils/dairy_math.dart';
import '../../domain/models/audit_event.dart';
import '../../domain/models/cow.dart';
import '../../domain/models/customer.dart';
import '../../domain/models/customer_delivery.dart';
import '../../domain/models/enums.dart';
import '../../domain/models/expense.dart';
import '../../domain/models/farm.dart';
import '../../domain/models/monthly_invoice.dart';
import '../../domain/models/payment.dart';
import '../../domain/repositories/dairy_repository.dart';
import '../../domain/services/billing_engine.dart';
import '../../domain/services/demo_data_seed.dart';

/// Complete offline-capable, SharedPreferences-backed DairyRepository.
///
/// Enforces identical farm membership, owner vs staff permissions, carry-forward
/// billing, idempotent payments, and offline sync queue + conflict detection
/// as the Firebase Cloud Functions & Firestore rules.
class LocalDairyRepository implements DairyRepository {
  LocalDairyRepository({this.prefs});

  final SharedPreferences? prefs;
  static const _storageKey = 'dl_local_store_v1';
  final _uuid = const Uuid();

  bool _isOnline = true;
  bool _loaded = false;
  DateTime? _lastSyncedAt;

  final Map<String, Farm> _farms = {};
  final Map<String, List<FarmMember>> _members = {};
  final Map<String, List<StaffInvite>> _invites = {};
  final Map<String, List<Customer>> _customers = {};
  final Map<String, List<Cow>> _cows = {};
  final Map<String, List<MilkProductionEntry>> _productions = {};
  final Map<String, List<HerdEvent>> _herdEvents = {};
  final Map<String, List<CustomerDelivery>> _deliveries = {};
  final Map<String, List<LedgerAdjustment>> _adjustments = {};
  final Map<String, List<MonthlyInvoice>> _invoices = {};
  final Map<String, List<Payment>> _payments = {};
  final Map<String, List<PaymentAllocation>> _allocations = {};
  final Map<String, List<Expense>> _expenses = {};
  final Map<String, List<AuditEvent>> _auditEvents = {};
  final Map<String, List<SyncQueueItem>> _syncQueue = {};
  /// Tracks confirmed remote delivery versions to detect offline sync conflicts.
  final Map<String, Map<String, int>> _remoteConfirmedDeliveryVersions = {};

  void _ensureLoaded() {
    if (_loaded) return;
    _loaded = true;
    final p = prefs;
    if (p == null) return;
    final raw = p.getString(_storageKey);
    if (raw == null || raw.isEmpty) return;
    try {
      final map = Map<String, dynamic>.from(jsonDecode(raw) as Map);
      if (map['lastSyncedAt'] is String) {
        _lastSyncedAt = DateTime.parse(map['lastSyncedAt'] as String);
      }
      final farmsMap = Map<String, dynamic>.from((map['farms'] as Map?) ?? {});
      for (final entry in farmsMap.entries) {
        _farms[entry.key] =
            Farm.fromJson(Map<String, dynamic>.from(entry.value as Map));
      }
      _loadListMap(map['members'], _members, FarmMember.fromJson);
      _loadListMap(map['invites'], _invites, StaffInvite.fromJson);
      _loadListMap(map['customers'], _customers, Customer.fromJson);
      _loadListMap(map['cows'], _cows, Cow.fromJson);
      _loadListMap(map['productions'], _productions, MilkProductionEntry.fromJson);
      _loadListMap(map['herdEvents'], _herdEvents, HerdEvent.fromJson);
      _loadListMap(map['deliveries'], _deliveries, CustomerDelivery.fromJson);
      _loadListMap(map['adjustments'], _adjustments, LedgerAdjustment.fromJson);
      _loadListMap(map['invoices'], _invoices, MonthlyInvoice.fromJson);
      _loadListMap(map['payments'], _payments, Payment.fromJson);
      _loadListMap(map['allocations'], _allocations, PaymentAllocation.fromJson);
      _loadListMap(map['expenses'], _expenses, Expense.fromJson);
      _loadListMap(map['auditEvents'], _auditEvents, AuditEvent.fromJson);
      _loadListMap(map['syncQueue'], _syncQueue, SyncQueueItem.fromJson);
    } catch (_) {
      // Ignore corrupt local cache and start clean
    }
  }

  void _loadListMap<T>(
    dynamic raw,
    Map<String, List<T>> target,
    T Function(Map<String, dynamic>) fromJson,
  ) {
    if (raw is! Map) return;
    for (final entry in raw.entries) {
      final list = (entry.value as List)
          .map((e) => fromJson(Map<String, dynamic>.from(e as Map)))
          .toList();
      target[entry.key as String] = list;
    }
  }

  Future<void> _persist() async {
    final p = prefs;
    if (p == null) return;
    final payload = {
      'lastSyncedAt': _lastSyncedAt?.toIso8601String(),
      'farms': _farms.map((k, v) => MapEntry(k, v.toJson())),
      'members': _encodeListMap(_members, (e) => e.toJson()),
      'invites': _encodeListMap(_invites, (e) => e.toJson()),
      'customers': _encodeListMap(_customers, (e) => e.toJson()),
      'cows': _encodeListMap(_cows, (e) => e.toJson()),
      'productions': _encodeListMap(_productions, (e) => e.toJson()),
      'herdEvents': _encodeListMap(_herdEvents, (e) => e.toJson()),
      'deliveries': _encodeListMap(_deliveries, (e) => e.toJson()),
      'adjustments': _encodeListMap(_adjustments, (e) => e.toJson()),
      'invoices': _encodeListMap(_invoices, (e) => e.toJson()),
      'payments': _encodeListMap(_payments, (e) => e.toJson()),
      'allocations': _encodeListMap(_allocations, (e) => e.toJson()),
      'expenses': _encodeListMap(_expenses, (e) => e.toJson()),
      'auditEvents': _encodeListMap(_auditEvents, (e) => e.toJson()),
      'syncQueue': _encodeListMap(_syncQueue, (e) => e.toJson()),
    };
    await p.setString(_storageKey, jsonEncode(payload));
  }

  Map<String, dynamic> _encodeListMap<T>(
    Map<String, List<T>> source,
    Map<String, dynamic> Function(T) toJson,
  ) {
    return source.map((k, v) => MapEntry(k, v.map(toJson).toList()));
  }

  FarmMember _requireMember(String farmId, String actorUid) {
    _ensureLoaded();
    final members = _members[farmId] ?? const [];
    for (final m in members) {
      if (m.uid == actorUid && m.active) return m;
    }
    throw PermissionDeniedException(
      'Access denied: you are not an active member of this farm.',
    );
  }

  FarmMember _requireOwner(String farmId, String actorUid) {
    final member = _requireMember(farmId, actorUid);
    if (!member.isOwner) {
      throw PermissionDeniedException(
        'Owner access required for this action.',
      );
    }
    return member;
  }

  void _requireOnline() {
    if (!_isOnline) {
      throw OfflineBlockedException(
        'Internet connection is required to verify billing and payments on the server.',
      );
    }
  }

  void _addAudit(
    String farmId, {
    required String action,
    required String entityType,
    required String entityId,
    required String actorUid,
    required String summary,
    Map<String, dynamic> metadata = const {},
  }) {
    _auditEvents.putIfAbsent(farmId, () => []).insert(
      0,
      AuditEvent(
        id: 'aud_${_uuid.v4().substring(0, 8)}',
        farmId: farmId,
        action: action,
        entityType: entityType,
        entityId: entityId,
        actorUid: actorUid,
        summary: summary,
        metadata: metadata,
        createdAt: DateTime.now(),
      ),
    );
  }

  @override
  bool get isOnline => _isOnline;

  @override
  void setOnlineStatus(bool isOnline) {
    _isOnline = isOnline;
  }

  @override
  Future<List<Farm>> getUserFarms(String uid) async {
    _ensureLoaded();
    final result = <Farm>[];
    for (final entry in _farms.entries) {
      final members = _members[entry.key] ?? const [];
      if (members.any((m) => m.uid == uid && m.active)) {
        result.add(entry.value);
      }
    }
    result.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return result;
  }

  @override
  Future<Farm> createFarm({
    required String ownerUid,
    required String ownerEmail,
    required String name,
    required String ownerName,
    required String phoneNumber,
    required String address,
    required int defaultPricePerLitrePaise,
    required int preferredDueDay,
    required String languageCode,
    required String timeZone,
    Uint8List? logoBytes,
    String? logoFileName,
  }) async {
    _ensureLoaded();
    if (name.trim().isEmpty) {
      throw ValidationException('Farm name is required.');
    }
    if (defaultPricePerLitrePaise <= 0) {
      throw ValidationException('Default price per litre must be positive.');
    }
    final now = DateTime.now();
    final farmId = 'farm_${_uuid.v4().substring(0, 8)}';
    String? logoDataUrl;
    if (logoBytes != null && logoBytes.isNotEmpty) {
      logoDataUrl = 'data:image/png;base64,${base64Encode(logoBytes)}';
    }
    final farm = Farm(
      id: farmId,
      name: name.trim(),
      ownerUid: ownerUid,
      ownerName: ownerName.trim(),
      phoneNumber: phoneNumber.trim(),
      address: address.trim(),
      logoUrl: logoDataUrl,
      defaultPricePerLitrePaise: defaultPricePerLitrePaise,
      preferredDueDay: preferredDueDay.clamp(1, 28),
      languageCode: languageCode,
      timeZone: timeZone,
      createdAt: now,
    );
    _farms[farmId] = farm;
    _members[farmId] = [
      FarmMember(
        uid: ownerUid,
        farmId: farmId,
        email: ownerEmail,
        displayName: ownerName.trim(),
        role: FarmRole.owner,
        joinedAt: now,
      ),
    ];
    _addAudit(
      farmId,
      action: 'farm_created',
      entityType: 'farm',
      entityId: farmId,
      actorUid: ownerUid,
      summary: 'Created farm ${farm.name}',
    );
    _lastSyncedAt = now;
    await _persist();
    return farm;
  }

  @override
  Future<Farm> updateFarm({
    required Farm farm,
    required String actorUid,
    Uint8List? logoBytes,
    String? logoFileName,
  }) async {
    _requireOwner(farm.id, actorUid);
    String? logoUrl = farm.logoUrl;
    if (logoBytes != null && logoBytes.isNotEmpty) {
      logoUrl = 'data:image/png;base64,${base64Encode(logoBytes)}';
    }
    final updated = farm.copyWith(logoUrl: logoUrl);
    _farms[farm.id] = updated;
    _addAudit(
      farm.id,
      action: 'farm_updated',
      entityType: 'farm',
      entityId: farm.id,
      actorUid: actorUid,
      summary: 'Updated farm settings for ${updated.name}',
    );
    await _persist();
    return updated;
  }

  @override
  Future<Farm> ensureDemoFarm(String ownerUid, String ownerEmail) async {
    _ensureLoaded();
    const demoId = 'demo_farm_1';
    if (_farms.containsKey(demoId)) {
      final members = _members[demoId] ?? [];
      if (!members.any((m) => m.uid == ownerUid)) {
        members.add(FarmMember(
          uid: ownerUid,
          farmId: demoId,
          email: ownerEmail,
          displayName: 'Demo Owner',
          role: FarmRole.owner,
          joinedAt: DateTime.now(),
        ));
        _members[demoId] = members;
        await _persist();
      }
      return _farms[demoId]!;
    }
    final bundle = DemoDataSeed.build(
      ownerUid: ownerUid,
      ownerEmail: ownerEmail,
    );
    _farms[demoId] = bundle.farm;
    _members[demoId] = List.of(bundle.members);
    _customers[demoId] = List.of(bundle.customers);
    _cows[demoId] = List.of(bundle.cows);
    _productions[demoId] = List.of(bundle.productions);
    _herdEvents[demoId] = List.of(bundle.herdEvents);
    _deliveries[demoId] = List.of(bundle.deliveries);
    _adjustments[demoId] = List.of(bundle.adjustments);
    _invoices[demoId] = List.of(bundle.invoices);
    _payments[demoId] = List.of(bundle.payments);
    _allocations[demoId] = List.of(bundle.allocations);
    _expenses[demoId] = List.of(bundle.expenses);
    _auditEvents[demoId] = List.of(bundle.auditEvents);
    _lastSyncedAt = DateTime.now();
    await _persist();
    return bundle.farm;
  }

  @override
  Future<List<FarmMember>> getFarmMembers(String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    return List.unmodifiable(_members[farmId] ?? const []);
  }

  @override
  Future<FarmRole> getUserRole(String farmId, String uid) async {
    return _requireMember(farmId, uid).role;
  }

  @override
  Future<List<StaffInvite>> getStaffInvites(
      String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    return List.unmodifiable(_invites[farmId] ?? const []);
  }

  @override
  Future<StaffInvite> inviteStaff({
    required String farmId,
    required String email,
    required FarmRole role,
    required String actorUid,
  }) async {
    _requireOwner(farmId, actorUid);
    final cleanEmail = email.trim().toLowerCase();
    if (cleanEmail.isEmpty || !cleanEmail.contains('@')) {
      throw ValidationException('Please provide a valid email address.');
    }
    final invite = StaffInvite(
      id: 'inv_${_uuid.v4().substring(0, 8)}',
      farmId: farmId,
      email: cleanEmail,
      role: role,
      invitedByUid: actorUid,
      status: 'pending',
      createdAt: DateTime.now(),
    );
    _invites.putIfAbsent(farmId, () => []).add(invite);
    _addAudit(
      farmId,
      action: 'staff_invited',
      entityType: 'invite',
      entityId: invite.id,
      actorUid: actorUid,
      summary: 'Invited $cleanEmail as ${role.value}',
    );
    await _persist();
    return invite;
  }

  /// Helper for tests and local multi-user workflows to attach an existing UID to a farm.
  Future<void> addMemberDirect({
    required String farmId,
    required FarmMember member,
    required String actorUid,
  }) async {
    _requireOwner(farmId, actorUid);
    final list = _members.putIfAbsent(farmId, () => []);
    list.removeWhere((m) => m.uid == member.uid);
    list.add(member);
    await _persist();
  }

  @override
  Future<void> updateMemberRole({
    required String farmId,
    required String targetUid,
    required FarmRole role,
    required String actorUid,
  }) async {
    _requireOwner(farmId, actorUid);
    final list = _members[farmId] ?? [];
    final idx = list.indexWhere((m) => m.uid == targetUid);
    if (idx < 0) throw ValidationException('Member not found.');
    list[idx] = list[idx].copyWith(role: role);
    await _persist();
  }

  @override
  Future<void> removeMember({
    required String farmId,
    required String targetUid,
    required String actorUid,
  }) async {
    _requireOwner(farmId, actorUid);
    final farm = _farms[farmId];
    if (farm != null && farm.ownerUid == targetUid) {
      throw ValidationException('Cannot remove the primary farm owner.');
    }
    final list = _members[farmId] ?? [];
    list.removeWhere((m) => m.uid == targetUid);
    await _persist();
  }

  @override
  Future<List<Customer>> getCustomers(String farmId, String actorUid,
      {bool includeArchived = true}) async {
    _requireMember(farmId, actorUid);
    final list = (_customers[farmId] ?? const [])
        .where((c) => includeArchived || !c.archived)
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  @override
  Future<Customer> saveCustomer({
    required Customer customer,
    required String actorUid,
  }) async {
    _requireMember(customer.farmId, actorUid);
    if (customer.name.trim().isEmpty) {
      throw ValidationException('Customer name is required.');
    }
    if (customer.pricePerLitrePaise <= 0) {
      throw ValidationException('Price per litre must be positive.');
    }
    final list = _customers.putIfAbsent(customer.farmId, () => []);
    final idx = list.indexWhere((c) => c.id == customer.id);
    final saved = customer.copyWith(updatedAt: DateTime.now());
    if (idx >= 0) {
      list[idx] = saved;
    } else {
      list.add(saved);
    }
    _addAudit(
      customer.farmId,
      action: idx >= 0 ? 'customer_updated' : 'customer_added',
      entityType: 'customer',
      entityId: saved.id,
      actorUid: actorUid,
      summary: '${idx >= 0 ? 'Updated' : 'Added'} customer ${saved.name}',
    );
    await _persist();
    return saved;
  }

  @override
  Future<Customer> archiveCustomer({
    required String farmId,
    required String customerId,
    required bool archived,
    required String actorUid,
  }) async {
    _requireMember(farmId, actorUid);
    final list = _customers[farmId] ?? [];
    final idx = list.indexWhere((c) => c.id == customerId);
    if (idx < 0) throw ValidationException('Customer not found.');
    final updated = list[idx].copyWith(archived: archived, updatedAt: DateTime.now());
    list[idx] = updated;
    _addAudit(
      farmId,
      action: archived ? 'customer_archived' : 'customer_restored',
      entityType: 'customer',
      entityId: customerId,
      actorUid: actorUid,
      summary: '${archived ? 'Archived' : 'Restored'} ${updated.name}',
    );
    await _persist();
    return updated;
  }

  @override
  Future<List<LedgerAdjustment>> getAdjustments(
      String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    return List.unmodifiable(_adjustments[farmId] ?? const []);
  }

  @override
  Future<LedgerAdjustment> addOpeningBalanceOrAdjustment({
    required String farmId,
    required String customerId,
    required int amountPaise,
    required DateTime effectiveDate,
    required String reason,
    required String actorUid,
    String kind = 'opening_balance',
  }) async {
    _requireOwner(farmId, actorUid);
    if (amountPaise == 0) {
      throw ValidationException('Adjustment amount cannot be zero.');
    }
    if (reason.trim().isEmpty) {
      throw ValidationException('Please enter a reason for this ledger adjustment.');
    }
    final adj = LedgerAdjustment(
      id: 'adj_${_uuid.v4().substring(0, 8)}',
      farmId: farmId,
      customerId: customerId,
      amountPaise: amountPaise,
      remainingPaise: amountPaise > 0 ? amountPaise : 0,
      effectiveDate: effectiveDate,
      periodKey: DairyMath.periodKey(effectiveDate.year, effectiveDate.month),
      reason: reason.trim(),
      kind: kind,
      createdByUid: actorUid,
      createdAt: DateTime.now(),
    );
    _adjustments.putIfAbsent(farmId, () => []).add(adj);
    _addAudit(
      farmId,
      action: 'ledger_adjustment_added',
      entityType: 'adjustment',
      entityId: adj.id,
      actorUid: actorUid,
      summary: 'Added $kind ${DairyMath.formatPaise(amountPaise)}: ${adj.reason}',
    );
    await _persist();
    return adj;
  }

  @override
  Future<List<Cow>> getCows(String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    final list = List<Cow>.from(_cows[farmId] ?? const []);
    list.sort((a, b) => a.earTag.compareTo(b.earTag));
    return list;
  }

  @override
  Future<Cow> saveCow({required Cow cow, required String actorUid}) async {
    _requireMember(cow.farmId, actorUid);
    if (cow.earTag.trim().isEmpty || cow.name.trim().isEmpty) {
      throw ValidationException('Ear tag and cow name are required.');
    }
    final list = _cows.putIfAbsent(cow.farmId, () => []);
    final duplicateTag = list.any((c) =>
        c.id != cow.id &&
        c.earTag.trim().toLowerCase() == cow.earTag.trim().toLowerCase());
    if (duplicateTag) {
      throw ValidationException('Ear tag "${cow.earTag}" is already registered.');
    }
    final idx = list.indexWhere((c) => c.id == cow.id);
    if (idx >= 0) {
      list[idx] = cow;
    } else {
      list.add(cow);
    }
    await _persist();
    return cow;
  }

  @override
  Future<List<MilkProductionEntry>> getProductions(
      String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    return List.unmodifiable(_productions[farmId] ?? const []);
  }

  @override
  Future<void> saveProductionBatch({
    required String farmId,
    required List<MilkProductionEntry> entries,
    required String actorUid,
  }) async {
    _requireMember(farmId, actorUid);
    final list = _productions.putIfAbsent(farmId, () => []);
    final queue = _syncQueue.putIfAbsent(farmId, () => []);
    final now = DateTime.now();

    for (final raw in entries) {
      final entry = raw.copyWith(
        recordedByUid: actorUid,
        updatedAt: now,
        syncState: _isOnline ? SyncRecordState.synced : SyncRecordState.pendingSync,
      );
      final idx = list.indexWhere((e) => e.id == entry.id);
      if (idx >= 0) {
        list[idx] = entry;
      } else {
        list.add(entry);
      }
      if (!_isOnline) {
        queue.removeWhere((q) => q.kind == 'production' && q.recordId == entry.id);
        queue.add(SyncQueueItem(
          id: 'sq_${entry.id}',
          farmId: farmId,
          kind: 'production',
          recordId: entry.id,
          payload: entry.toJson(),
          baseVersion: 1,
          state: SyncRecordState.pendingSync,
          queuedAt: now,
        ));
      }
    }
    if (_isOnline) _lastSyncedAt = now;
    await _persist();
  }

  @override
  Future<List<HerdEvent>> getHerdEvents(String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    final list = List<HerdEvent>.from(_herdEvents[farmId] ?? const []);
    list.sort((a, b) => b.eventDate.compareTo(a.eventDate));
    return list;
  }

  @override
  Future<HerdEvent> saveHerdEvent({
    required HerdEvent event,
    required String actorUid,
  }) async {
    _requireMember(event.farmId, actorUid);
    final list = _herdEvents.putIfAbsent(event.farmId, () => []);
    final idx = list.indexWhere((e) => e.id == event.id);
    if (idx >= 0) {
      list[idx] = event;
    } else {
      list.add(event);
    }
    await _persist();
    return event;
  }

  @override
  Future<List<CustomerDelivery>> getDeliveries(
      String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    return List.unmodifiable(_deliveries[farmId] ?? const []);
  }

  /// Simulates an external server-side confirmed edit so tests can verify offline conflict detection.
  void simulateRemoteDeliveryConfirmation({
    required String farmId,
    required String deliveryId,
    required int newServerVersion,
  }) {
    _remoteConfirmedDeliveryVersions.putIfAbsent(farmId, () => {})[deliveryId] =
        newServerVersion;
  }

  @override
  Future<void> saveDeliveriesBatch({
    required String farmId,
    required List<CustomerDelivery> deliveries,
    required String actorUid,
  }) async {
    _requireMember(farmId, actorUid);
    final list = _deliveries.putIfAbsent(farmId, () => []);
    final queue = _syncQueue.putIfAbsent(farmId, () => []);
    final now = DateTime.now();

    for (final raw in deliveries) {
      final deterministicId =
          CustomerDelivery.makeId(raw.customerId, raw.dateKey, raw.shift);
      final idx = list.indexWhere((d) => d.id == deterministicId);
      final existing = idx >= 0 ? list[idx] : null;

      if (existing != null && existing.isLockedByBilling) {
        throw ValidationException(
          'Delivery on ${raw.dateKey} (${raw.shift.value}) is already billed. Use invoice correction workflow.',
        );
      }

      final baseVersion = existing?.version ?? 0;
      final nextVersion = _isOnline ? baseVersion + 1 : baseVersion;
      final saved = CustomerDelivery(
        id: deterministicId,
        farmId: farmId,
        customerId: raw.customerId,
        dateKey: raw.dateKey,
        shift: raw.shift,
        expectedMl: raw.expectedMl,
        quantityMl: raw.quantityMl,
        ratePerLitrePaise: raw.ratePerLitrePaise,
        status: raw.status,
        notes: raw.notes,
        billedInvoiceId: existing?.billedInvoiceId,
        recordedByUid: actorUid,
        updatedAt: now,
        version: nextVersion == 0 ? 1 : nextVersion,
        syncState: _isOnline ? SyncRecordState.synced : SyncRecordState.pendingSync,
      );

      if (idx >= 0) {
        list[idx] = saved;
      } else {
        list.add(saved);
      }

      if (!_isOnline) {
        queue.removeWhere((q) => q.kind == 'delivery' && q.recordId == deterministicId);
        queue.add(SyncQueueItem(
          id: 'sq_$deterministicId',
          farmId: farmId,
          kind: 'delivery',
          recordId: deterministicId,
          payload: saved.toJson(),
          baseVersion: baseVersion,
          state: SyncRecordState.pendingSync,
          queuedAt: now,
        ));
      }
    }
    if (_isOnline) _lastSyncedAt = now;
    await _persist();
  }

  @override
  Future<List<MonthlyInvoice>> getInvoices(
      String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    final now = DateTime.now();
    final list = (_invoices[farmId] ?? const [])
        .map((inv) => inv.copyWith(status: inv.effectiveStatus(now)))
        .toList()
      ..sort((a, b) => b.periodKey.compareTo(a.periodKey));
    return list;
  }

  @override
  Future<MonthlyInvoice> finalizeInvoice({
    required String farmId,
    required String customerId,
    required int year,
    required int month,
    required String actorUid,
  }) async {
    _requireOnline();
    _requireOwner(farmId, actorUid);
    final farm = _farms[farmId];
    if (farm == null) throw ValidationException('Farm not found.');
    final customers = _customers[farmId] ?? [];
    final custIdx = customers.indexWhere((c) => c.id == customerId);
    if (custIdx < 0) throw ValidationException('Customer not found.');
    final customer = customers[custIdx];

    final periodKey = DairyMath.periodKey(year, month);
    final invoiceId = MonthlyInvoice.makeId(customerId, periodKey);
    final invList = _invoices.putIfAbsent(farmId, () => []);

    // Idempotency: return existing active invoice if already finalized!
    for (final existing in invList) {
      if (existing.id == invoiceId && existing.status != InvoiceStatus.draft) {
        return existing.copyWith(status: existing.effectiveStatus(DateTime.now()));
      }
    }

    final deliveries = _deliveries[farmId] ?? [];
    final adjustments = _adjustments[farmId] ?? [];
    final seq = (invList.where((i) => i.periodKey == periodKey).length + 1)
        .toString()
        .padLeft(3, '0');
    final invNumber =
        'DL-${year.toString().padLeft(4, '0')}${month.toString().padLeft(2, '0')}-$seq';
    final now = DateTime.now();

    final draft = BillingEngine.buildDraftInvoice(
      farmId: farmId,
      customer: customer,
      year: year,
      month: month,
      preferredDueDay: farm.preferredDueDay,
      allCustomerDeliveries: deliveries,
      allCustomerInvoices: invList,
      allCustomerAdjustments: adjustments,
      draftInvoiceNumber: invNumber,
      now: now,
    );

    // Apply any available advance customer credit automatically on finalization
    var creditApplied = 0;
    if (customer.creditBalancePaise > 0 && draft.netCurrentChargesPaise > 0) {
      creditApplied = customer.creditBalancePaise < draft.netCurrentChargesPaise
          ? customer.creditBalancePaise
          : draft.netCurrentChargesPaise;
      customers[custIdx] = customer.copyWith(
        creditBalancePaise: customer.creditBalancePaise - creditApplied,
        updatedAt: now,
      );
    }

    var finalized = draft.copyWith(
      paidPaise: creditApplied,
      status: InvoiceStatus.unpaid,
      finalizedByUid: actorUid,
      finalizedAt: now,
    );
    finalized = finalized.copyWith(status: finalized.effectiveStatus(now));
    // Store original snapshot for future audit preservation
    finalized = finalized.copyWith(originalSnapshotJson: finalized.toJson());

    invList.removeWhere((i) => i.id == invoiceId);
    invList.add(finalized);

    // Mark confirmed deliveries as billed
    for (var i = 0; i < deliveries.length; i++) {
      final d = deliveries[i];
      if (d.customerId == customerId &&
          d.periodKey == periodKey &&
          d.status.isBillable) {
        deliveries[i] = d.copyWith(billedInvoiceId: finalized.id);
      }
    }

    _addAudit(
      farmId,
      action: 'invoice_finalized',
      entityType: 'invoice',
      entityId: finalized.id,
      actorUid: actorUid,
      summary:
          'Finalized ${finalized.invoiceNumber} for ${customer.name} (${DairyMath.formatPaise(finalized.netCurrentChargesPaise)})',
    );
    await _persist();
    return finalized;
  }

  @override
  Future<List<MonthlyInvoice>> bulkFinalizeInvoices({
    required String farmId,
    required int year,
    required int month,
    required String actorUid,
  }) async {
    _requireOnline();
    _requireOwner(farmId, actorUid);
    final customers = _customers[farmId] ?? const [];
    final periodKey = DairyMath.periodKey(year, month);
    final deliveries = _deliveries[farmId] ?? const [];
    final results = <MonthlyInvoice>[];

    for (final c in customers) {
      final hasBillable = deliveries.any((d) =>
          d.customerId == c.id &&
          d.periodKey == periodKey &&
          d.status.isBillable);
      final hasAlready = (_invoices[farmId] ?? const [])
          .any((inv) => inv.id == MonthlyInvoice.makeId(c.id, periodKey));
      if (!c.archived || hasBillable || hasAlready) {
        if (hasBillable || hasAlready) {
          results.add(await finalizeInvoice(
            farmId: farmId,
            customerId: c.id,
            year: year,
            month: month,
            actorUid: actorUid,
          ));
        }
      }
    }
    return results;
  }

  @override
  Future<MonthlyInvoice> correctInvoice({
    required String farmId,
    required String invoiceId,
    required String reason,
    required String actorUid,
  }) async {
    _requireOnline();
    _requireOwner(farmId, actorUid);
    if (reason.trim().isEmpty) {
      throw ValidationException('Correction reason is required.');
    }
    final invList = _invoices[farmId] ?? [];
    final idx = invList.indexWhere((i) => i.id == invoiceId);
    if (idx < 0) throw ValidationException('Invoice not found.');
    final existing = invList[idx];

    final farm = _farms[farmId]!;
    final customer = (_customers[farmId] ?? [])
        .firstWhere((c) => c.id == existing.customerId);
    final parsed = DairyMath.parsePeriodKey(existing.periodKey);
    final rebuilt = BillingEngine.buildDraftInvoice(
      farmId: farmId,
      customer: customer,
      year: parsed.year,
      month: parsed.month,
      preferredDueDay: farm.preferredDueDay,
      allCustomerDeliveries: _deliveries[farmId] ?? const [],
      allCustomerInvoices: invList.where((i) => i.id != invoiceId).toList(),
      allCustomerAdjustments: _adjustments[farmId] ?? const [],
      draftInvoiceNumber: existing.invoiceNumber,
      now: existing.issueDate,
    );

    final now = DateTime.now();
    final correction = InvoiceCorrection(
      reason: reason.trim(),
      correctedByUid: actorUid,
      correctedAt: now,
      previousNewChargesPaise: existing.newMilkChargesPaise,
      updatedNewChargesPaise: rebuilt.newMilkChargesPaise,
      previousTotalMl: existing.totalLitresMl,
      updatedTotalMl: rebuilt.totalLitresMl,
    );

    final preservedOriginal =
        existing.originalSnapshotJson ?? existing.toJson();

    var corrected = existing.copyWith(
      totalLitresMl: rebuilt.totalLitresMl,
      newMilkChargesPaise: rebuilt.newMilkChargesPaise,
      adjustmentsPaise: rebuilt.adjustmentsPaise,
      lineItems: rebuilt.lineItems,
      revision: existing.revision + 1,
      originalSnapshotJson: preservedOriginal,
      correctionHistory: [...existing.correctionHistory, correction],
    );
    corrected = corrected.copyWith(status: corrected.effectiveStatus(now));
    invList[idx] = corrected;

    _addAudit(
      farmId,
      action: 'invoice_corrected',
      entityType: 'invoice',
      entityId: invoiceId,
      actorUid: actorUid,
      summary:
          'Corrected ${corrected.invoiceNumber} (Rev ${corrected.revision}): ${reason.trim()}',
    );
    await _persist();
    return corrected;
  }

  @override
  Future<List<Payment>> getPayments(String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    final list = List<Payment>.from(_payments[farmId] ?? const []);
    list.sort((a, b) => b.paymentDate.compareTo(a.paymentDate));
    return list;
  }

  @override
  Future<List<PaymentAllocation>> getAllocations(
      String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    return List.unmodifiable(_allocations[farmId] ?? const []);
  }

  @override
  Future<PaymentResult> recordPayment({
    required String farmId,
    required String customerId,
    required int amountPaise,
    required DateTime paymentDate,
    required PaymentMethod method,
    required String reference,
    required String notes,
    required String? targetInvoiceId,
    required String idempotencyKey,
    required String actorUid,
  }) async {
    _requireOnline();
    _requireOwner(farmId, actorUid);
    final customers = _customers[farmId] ?? [];
    final custIdx = customers.indexWhere((c) => c.id == customerId);
    if (custIdx < 0) throw ValidationException('Customer not found.');

    final invList = _invoices.putIfAbsent(farmId, () => []);
    final adjList = _adjustments.putIfAbsent(farmId, () => []);
    final payList = _payments.putIfAbsent(farmId, () => []);
    final allocList = _allocations.putIfAbsent(farmId, () => []);

    final result = BillingEngine.allocatePayment(
      paymentId: 'pay_${_uuid.v4().substring(0, 8)}',
      farmId: farmId,
      customer: customers[custIdx],
      amountPaise: amountPaise,
      paymentDate: paymentDate,
      method: method,
      reference: reference.trim(),
      notes: notes.trim(),
      targetInvoiceId: targetInvoiceId,
      idempotencyKey: idempotencyKey,
      recordedByUid: actorUid,
      existingInvoices: invList,
      existingAdjustments: adjList,
      existingPayments: payList,
    );

    if (result.wasDuplicate) return result;

    payList.add(result.payment);
    allocList.addAll(result.allocations);
    for (final uInv in result.updatedInvoices) {
      final idx = invList.indexWhere((i) => i.id == uInv.id);
      if (idx >= 0) invList[idx] = uInv;
    }
    for (final uAdj in result.updatedAdjustments) {
      final idx = adjList.indexWhere((a) => a.id == uAdj.id);
      if (idx >= 0) adjList[idx] = uAdj;
    }
    if (result.creditAdjustment != null) {
      adjList.add(result.creditAdjustment!);
    }
    customers[custIdx] = result.updatedCustomer;

    _addAudit(
      farmId,
      action: 'payment_recorded',
      entityType: 'payment',
      entityId: result.payment.id,
      actorUid: actorUid,
      summary:
          'Recorded ${DairyMath.formatPaise(amountPaise)} (${method.displayLabel}) for ${customers[custIdx].name}',
    );
    await _persist();
    return result;
  }

  @override
  Future<void> reversePayment({
    required String farmId,
    required String paymentId,
    required String reason,
    required String actorUid,
  }) async {
    _requireOnline();
    _requireOwner(farmId, actorUid);
    if (reason.trim().isEmpty) {
      throw ValidationException('Reversal reason is required.');
    }
    final payList = _payments[farmId] ?? [];
    final pIdx = payList.indexWhere((p) => p.id == paymentId);
    if (pIdx < 0) throw ValidationException('Payment not found.');
    final payment = payList[pIdx];
    if (payment.reversed) {
      throw ValidationException('Payment has already been reversed.');
    }

    final now = DateTime.now();
    payList[pIdx] = payment.copyWith(
      reversed: true,
      reversalReason: reason.trim(),
      reversedByUid: actorUid,
      reversedAt: now,
    );

    final allocList = _allocations[farmId] ?? [];
    final invList = _invoices[farmId] ?? [];
    final adjList = _adjustments[farmId] ?? [];

    for (var i = 0; i < allocList.length; i++) {
      final a = allocList[i];
      if (a.paymentId != paymentId || a.reversed) continue;
      allocList[i] = a.copyWith(reversed: true);

      if (a.invoiceId != null) {
        final invIdx = invList.indexWhere((inv) => inv.id == a.invoiceId);
        if (invIdx >= 0) {
          final inv = invList[invIdx];
          final newPaid = (inv.paidPaise - a.amountPaise).clamp(0, inv.paidPaise);
          final updated = inv.copyWith(paidPaise: newPaid);
          invList[invIdx] = updated.copyWith(status: updated.effectiveStatus(now));
        }
      }
      if (a.adjustmentId != null) {
        final adjIdx = adjList.indexWhere((adj) => adj.id == a.adjustmentId);
        if (adjIdx >= 0) {
          final adj = adjList[adjIdx];
          adjList[adjIdx] = adj.copyWith(
            remainingPaise: adj.remainingPaise + a.amountPaise,
          );
        }
      }
    }

    if (payment.unallocatedCreditPaise > 0) {
      final custList = _customers[farmId] ?? [];
      final cIdx = custList.indexWhere((c) => c.id == payment.customerId);
      if (cIdx >= 0) {
        final cust = custList[cIdx];
        final nextCredit =
            (cust.creditBalancePaise - payment.unallocatedCreditPaise)
                .clamp(0, cust.creditBalancePaise);
        custList[cIdx] = cust.copyWith(creditBalancePaise: nextCredit);
      }
      for (var i = 0; i < adjList.length; i++) {
        if (adjList[i].sourcePaymentId == paymentId) {
          adjList[i] = adjList[i].copyWith(reversed: true);
        }
      }
    }

    _addAudit(
      farmId,
      action: 'payment_reversed',
      entityType: 'payment',
      entityId: paymentId,
      actorUid: actorUid,
      summary:
          'Reversed payment ${DairyMath.formatPaise(payment.amountPaise)}: ${reason.trim()}',
    );
    await _persist();
  }

  @override
  Future<List<Expense>> getExpenses(String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    final list = List<Expense>.from(_expenses[farmId] ?? const []);
    list.sort((a, b) => b.expenseDate.compareTo(a.expenseDate));
    return list;
  }

  @override
  Future<Expense> saveExpense({
    required Expense expense,
    required String actorUid,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    _requireMember(expense.farmId, actorUid);
    if (expense.amountPaise <= 0) {
      throw ValidationException('Expense amount must be positive.');
    }
    var receiptUrl = expense.receiptUrl;
    if (receiptBytes != null && receiptBytes.isNotEmpty) {
      receiptUrl = 'data:application/octet-stream;base64,${base64Encode(receiptBytes)}';
    }
    final saved = Expense(
      id: expense.id,
      farmId: expense.farmId,
      amountPaise: expense.amountPaise,
      expenseDate: expense.expenseDate,
      category: expense.category,
      receiptUrl: receiptUrl,
      notes: expense.notes,
      recordedByUid: actorUid,
      createdAt: expense.createdAt,
    );
    final list = _expenses.putIfAbsent(expense.farmId, () => []);
    final idx = list.indexWhere((e) => e.id == saved.id);
    if (idx >= 0) {
      list[idx] = saved;
    } else {
      list.add(saved);
    }
    _addAudit(
      expense.farmId,
      action: 'expense_saved',
      entityType: 'expense',
      entityId: saved.id,
      actorUid: actorUid,
      summary:
          'Recorded ${saved.category.displayLabel} expense ${DairyMath.formatPaise(saved.amountPaise)}',
    );
    await _persist();
    return saved;
  }

  @override
  Future<List<AuditEvent>> getAuditEvents(
      String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    return List.unmodifiable(_auditEvents[farmId] ?? const []);
  }

  @override
  Future<List<SyncQueueItem>> getSyncQueue(String farmId) async {
    _ensureLoaded();
    return List.unmodifiable(_syncQueue[farmId] ?? const []);
  }

  @override
  Future<SyncStatusSummary> getSyncStatus(String farmId) async {
    _ensureLoaded();
    final q = _syncQueue[farmId] ?? const [];
    final pending = q.where((i) => i.state == SyncRecordState.pendingSync).length;
    final failed = q.where((i) => i.state == SyncRecordState.failed).length;
    return SyncStatusSummary(
      pendingCount: pending,
      failedCount: failed,
      lastSyncedAt: _lastSyncedAt,
      isOnline: _isOnline,
    );
  }

  @override
  Future<SyncStatusSummary> syncPending(String farmId, String actorUid) async {
    _requireMember(farmId, actorUid);
    if (!_isOnline) {
      return getSyncStatus(farmId);
    }
    final queue = _syncQueue[farmId] ?? [];
    final remaining = <SyncQueueItem>[];
    final now = DateTime.now();

    for (final item in queue) {
      if (item.kind == 'production') {
        final list = _productions[farmId] ?? [];
        final idx = list.indexWhere((p) => p.id == item.recordId);
        if (idx >= 0) {
          list[idx] = list[idx].copyWith(
            syncState: SyncRecordState.synced,
            syncError: null,
          );
        }
      } else if (item.kind == 'delivery') {
        final list = _deliveries[farmId] ?? [];
        final idx = list.indexWhere((d) => d.id == item.recordId);
        final remoteVersions = _remoteConfirmedDeliveryVersions[farmId] ?? {};
        final remoteVer = remoteVersions[item.recordId];
        if (remoteVer != null && remoteVer > item.baseVersion) {
          // Conflict detected: do NOT silently overwrite confirmed remote record!
          const msg =
              'Conflict: confirmed record was updated on another device. Review before overwriting.';
          remaining.add(item.copyWith(
            state: SyncRecordState.failed,
            errorMessage: msg,
          ));
          if (idx >= 0) {
            list[idx] = list[idx].copyWith(
              syncState: SyncRecordState.failed,
              syncError: msg,
            );
          }
          continue;
        }
        if (idx >= 0) {
          list[idx] = list[idx].copyWith(
            version: list[idx].version + 1,
            syncState: SyncRecordState.synced,
            syncError: null,
          );
        }
      }
    }

    _syncQueue[farmId] = remaining;
    if (remaining.isEmpty) {
      _lastSyncedAt = now;
    }
    await _persist();
    return getSyncStatus(farmId);
  }
}
