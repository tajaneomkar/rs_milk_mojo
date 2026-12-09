import 'dart:convert';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart' as fb_auth;
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'package:uuid/uuid.dart';
import '../../config/firebase_options.dart';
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
import 'local_dairy_repository.dart';

/// Cloud Firestore + Storage + Cloud Functions repository with offline draft queue
/// and Windows HTTPS callable fallback.
class FirebaseDairyRepository implements DairyRepository {
  FirebaseDairyRepository({
    required FirebaseFirestore firestore,
    required FirebaseStorage storage,
    required FirebaseFunctions functions,
    required fb_auth.FirebaseAuth auth,
    required SharedPreferences prefs,
  })  : _db = firestore,
        _storage = storage,
        _functions = functions,
        _auth = auth,
        _prefs = prefs,
        _demoFallback = LocalDairyRepository(prefs: prefs);

  final FirebaseFirestore _db;
  final FirebaseStorage _storage;
  final FirebaseFunctions _functions;
  final fb_auth.FirebaseAuth _auth;
  final SharedPreferences _prefs;
  final LocalDairyRepository _demoFallback;
  final _uuid = const Uuid();

  bool _isOnline = true;
  DateTime? _lastSyncedAt;

  static const _queuePrefix = 'dl_fb_sync_queue_';

  CollectionReference<Map<String, dynamic>> _farmCol(String farmId, String sub) =>
      _db.collection('farms').doc(farmId).collection(sub);

  Future<Map<String, dynamic>> _callFunction(
    String name,
    Map<String, dynamic> payload,
  ) async {
    if (!_isOnline) {
      throw OfflineBlockedException(
        'Internet connection is required for billing and payment verification.',
      );
    }
    try {
      final callable = _functions.httpsCallable(name);
      final res = await callable.call<Map<String, dynamic>>(payload);
      return Map<String, dynamic>.from(res.data);
    } on MissingPluginException {
      return _callFunctionViaHttp(name, payload);
    } on UnimplementedError {
      return _callFunctionViaHttp(name, payload);
    } on FirebaseFunctionsException catch (e) {
      if (e.code == 'permission-denied') {
        throw PermissionDeniedException(e.message ?? 'Owner access required.');
      }
      throw DairyException(e.message ?? 'Server operation failed (${e.code}).');
    }
  }

  /// Supported HTTPS fallback for Windows when cloud_functions native C++ plugin is unavailable.
  Future<Map<String, dynamic>> _callFunctionViaHttp(
    String name,
    Map<String, dynamic> payload,
  ) async {
    final token = await _auth.currentUser?.getIdToken();
    final projectId = DefaultFirebaseOptions.projectId.isNotEmpty
        ? DefaultFirebaseOptions.projectId
        : 'dairy-ledger-local';
    final uri = DefaultFirebaseOptions.useEmulator
        ? Uri.http(
            '${DefaultFirebaseOptions.emulatorHost}:5001',
            '/$projectId/us-central1/$name',
          )
        : Uri.https(
            'us-central1-$projectId.cloudfunctions.net',
            '/$name',
          );

    final resp = await http.post(
      uri,
      headers: {
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      },
      body: jsonEncode({'data': payload}),
    );
    if (resp.statusCode >= 400) {
      throw DairyException('Cloud Function $name failed (${resp.statusCode}): ${resp.body}');
    }
    final decoded = jsonDecode(resp.body) as Map<String, dynamic>;
    final result = decoded['result'] ?? decoded['data'] ?? decoded;
    return Map<String, dynamic>.from(result as Map);
  }

  Future<List<SyncQueueItem>> _loadQueue(String farmId) async {
    final raw = _prefs.getString('$_queuePrefix$farmId');
    if (raw == null || raw.isEmpty) return [];
    final list = jsonDecode(raw) as List;
    return list
        .map((e) => SyncQueueItem.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> _saveQueue(String farmId, List<SyncQueueItem> items) async {
    await _prefs.setString(
      '$_queuePrefix$farmId',
      jsonEncode(items.map((e) => e.toJson()).toList()),
    );
  }

  @override
  bool get isOnline => _isOnline;

  @override
  void setOnlineStatus(bool isOnline) {
    _isOnline = isOnline;
    _demoFallback.setOnlineStatus(isOnline);
  }

  @override
  Future<Farm> ensureDemoFarm(String ownerUid, String ownerEmail) =>
      _demoFallback.ensureDemoFarm(ownerUid, ownerEmail);

  @override
  Future<List<Farm>> getUserFarms(String uid) async {
    final memberships = await _db
        .collectionGroup('members')
        .where('uid', isEqualTo: uid)
        .where('active', isEqualTo: true)
        .get();
    final farms = <Farm>[];
    for (final m in memberships.docs) {
      final farmId = m.data()['farmId'] as String?;
      if (farmId == null) continue;
      final farmDoc = await _db.collection('farms').doc(farmId).get();
      if (farmDoc.exists && farmDoc.data() != null) {
        farms.add(Farm.fromJson(farmDoc.data()!));
      }
    }
    farms.sort((a, b) => a.createdAt.compareTo(b.createdAt));
    return farms;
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
    final now = DateTime.now();
    final farmRef = _db.collection('farms').doc();
    final farmId = farmRef.id;
    String? logoUrl;
    if (logoBytes != null && logoBytes.isNotEmpty) {
      final ref = _storage.ref('farms/$farmId/logo/${logoFileName ?? 'logo.png'}');
      await ref.putData(logoBytes);
      logoUrl = await ref.getDownloadURL();
    }
    final farm = Farm(
      id: farmId,
      name: name.trim(),
      ownerUid: ownerUid,
      ownerName: ownerName.trim(),
      phoneNumber: phoneNumber.trim(),
      address: address.trim(),
      logoUrl: logoUrl,
      defaultPricePerLitrePaise: defaultPricePerLitrePaise,
      preferredDueDay: preferredDueDay.clamp(1, 28),
      languageCode: languageCode,
      timeZone: timeZone,
      createdAt: now,
    );

    final batch = _db.batch();
    batch.set(farmRef, farm.toJson());
    batch.set(
      farmRef.collection('members').doc(ownerUid),
      FarmMember(
        uid: ownerUid,
        farmId: farmId,
        email: ownerEmail,
        displayName: ownerName.trim(),
        role: FarmRole.owner,
        joinedAt: now,
      ).toJson(),
    );
    await batch.commit();
    _lastSyncedAt = now;
    return farm;
  }

  @override
  Future<Farm> updateFarm({
    required Farm farm,
    required String actorUid,
    Uint8List? logoBytes,
    String? logoFileName,
  }) async {
    String? logoUrl = farm.logoUrl;
    if (logoBytes != null && logoBytes.isNotEmpty) {
      final ref =
          _storage.ref('farms/${farm.id}/logo/${logoFileName ?? 'logo.png'}');
      await ref.putData(logoBytes);
      logoUrl = await ref.getDownloadURL();
    }
    final updated = farm.copyWith(logoUrl: logoUrl);
    await _db.collection('farms').doc(farm.id).set(updated.toJson(), SetOptions(merge: true));
    return updated;
  }

  @override
  Future<List<FarmMember>> getFarmMembers(String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'members').get();
    return snap.docs.map((d) => FarmMember.fromJson(d.data())).toList();
  }

  @override
  Future<FarmRole> getUserRole(String farmId, String uid) async {
    final doc = await _farmCol(farmId, 'members').doc(uid).get();
    if (!doc.exists || doc.data() == null) {
      throw PermissionDeniedException('Not a member of this farm.');
    }
    return FarmRole.fromString(doc.data()!['role'] as String?);
  }

  @override
  Future<List<StaffInvite>> getStaffInvites(
      String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'invites').get();
    return snap.docs.map((d) => StaffInvite.fromJson(d.data())).toList();
  }

  @override
  Future<StaffInvite> inviteStaff({
    required String farmId,
    required String email,
    required FarmRole role,
    required String actorUid,
  }) async {
    final data = await _callFunction('inviteFarmStaff', {
      'farmId': farmId,
      'email': email.trim().toLowerCase(),
      'role': role.value,
    });
    return StaffInvite.fromJson(data);
  }

  @override
  Future<void> updateMemberRole({
    required String farmId,
    required String targetUid,
    required FarmRole role,
    required String actorUid,
  }) async {
    await _farmCol(farmId, 'members')
        .doc(targetUid)
        .update({'role': role.value});
  }

  @override
  Future<void> removeMember({
    required String farmId,
    required String targetUid,
    required String actorUid,
  }) async {
    await _farmCol(farmId, 'members').doc(targetUid).delete();
  }

  @override
  Future<List<Customer>> getCustomers(String farmId, String actorUid,
      {bool includeArchived = true}) async {
    Query<Map<String, dynamic>> q = _farmCol(farmId, 'customers');
    if (!includeArchived) {
      q = q.where('archived', isEqualTo: false);
    }
    final snap = await q.get();
    final list = snap.docs.map((d) => Customer.fromJson(d.data())).toList();
    list.sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    return list;
  }

  @override
  Future<Customer> saveCustomer({
    required Customer customer,
    required String actorUid,
  }) async {
    final saved = customer.copyWith(updatedAt: DateTime.now());
    await _farmCol(customer.farmId, 'customers')
        .doc(saved.id)
        .set(saved.toJson(), SetOptions(merge: true));
    return saved;
  }

  @override
  Future<Customer> archiveCustomer({
    required String farmId,
    required String customerId,
    required bool archived,
    required String actorUid,
  }) async {
    final ref = _farmCol(farmId, 'customers').doc(customerId);
    await ref.update({
      'archived': archived,
      'updatedAt': DateTime.now().toIso8601String(),
    });
    final snap = await ref.get();
    return Customer.fromJson(snap.data()!);
  }

  @override
  Future<List<LedgerAdjustment>> getAdjustments(
      String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'adjustments').get();
    return snap.docs.map((d) => LedgerAdjustment.fromJson(d.data())).toList();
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
    await _farmCol(farmId, 'adjustments').doc(adj.id).set(adj.toJson());
    return adj;
  }

  @override
  Future<List<Cow>> getCows(String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'cows').get();
    final list = snap.docs.map((d) => Cow.fromJson(d.data())).toList();
    list.sort((a, b) => a.earTag.compareTo(b.earTag));
    return list;
  }

  @override
  Future<Cow> saveCow({required Cow cow, required String actorUid}) async {
    await _farmCol(cow.farmId, 'cows').doc(cow.id).set(cow.toJson());
    return cow;
  }

  @override
  Future<List<MilkProductionEntry>> getProductions(
      String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'productions')
        .orderBy('dateKey', descending: true)
        .limit(500)
        .get();
    return snap.docs
        .map((d) => MilkProductionEntry.fromJson(d.data()))
        .toList();
  }

  @override
  Future<void> saveProductionBatch({
    required String farmId,
    required List<MilkProductionEntry> entries,
    required String actorUid,
  }) async {
    final now = DateTime.now();
    if (!_isOnline) {
      final queue = await _loadQueue(farmId);
      for (final e in entries) {
        final pending = e.copyWith(
          recordedByUid: actorUid,
          updatedAt: now,
          syncState: SyncRecordState.pendingSync,
        );
        queue.removeWhere((q) => q.kind == 'production' && q.recordId == e.id);
        queue.add(SyncQueueItem(
          id: 'sq_${e.id}',
          farmId: farmId,
          kind: 'production',
          recordId: e.id,
          payload: pending.toJson(),
          baseVersion: 1,
          state: SyncRecordState.pendingSync,
          queuedAt: now,
        ));
      }
      await _saveQueue(farmId, queue);
      return;
    }

    final batch = _db.batch();
    for (final e in entries) {
      final synced = e.copyWith(
        recordedByUid: actorUid,
        updatedAt: now,
        syncState: SyncRecordState.synced,
      );
      batch.set(_farmCol(farmId, 'productions').doc(synced.id), synced.toJson());
    }
    await batch.commit();
    _lastSyncedAt = now;
  }

  @override
  Future<List<HerdEvent>> getHerdEvents(String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'herd_events')
        .orderBy('eventDate', descending: true)
        .get();
    return snap.docs.map((d) => HerdEvent.fromJson(d.data())).toList();
  }

  @override
  Future<HerdEvent> saveHerdEvent({
    required HerdEvent event,
    required String actorUid,
  }) async {
    await _farmCol(event.farmId, 'herd_events')
        .doc(event.id)
        .set(event.toJson());
    return event;
  }

  @override
  Future<List<CustomerDelivery>> getDeliveries(
      String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'deliveries')
        .orderBy('dateKey', descending: true)
        .limit(1500)
        .get();
    return snap.docs.map((d) => CustomerDelivery.fromJson(d.data())).toList();
  }

  @override
  Future<void> saveDeliveriesBatch({
    required String farmId,
    required List<CustomerDelivery> deliveries,
    required String actorUid,
  }) async {
    final now = DateTime.now();
    if (!_isOnline) {
      final queue = await _loadQueue(farmId);
      for (final d in deliveries) {
        final id = CustomerDelivery.makeId(d.customerId, d.dateKey, d.shift);
        final pending = d.copyWith(
          recordedByUid: actorUid,
          updatedAt: now,
          syncState: SyncRecordState.pendingSync,
        );
        queue.removeWhere((q) => q.kind == 'delivery' && q.recordId == id);
        queue.add(SyncQueueItem(
          id: 'sq_$id',
          farmId: farmId,
          kind: 'delivery',
          recordId: id,
          payload: pending.toJson(),
          baseVersion: d.version,
          state: SyncRecordState.pendingSync,
          queuedAt: now,
        ));
      }
      await _saveQueue(farmId, queue);
      return;
    }

    final batch = _db.batch();
    for (final d in deliveries) {
      final id = CustomerDelivery.makeId(d.customerId, d.dateKey, d.shift);
      final synced = CustomerDelivery(
        id: id,
        farmId: farmId,
        customerId: d.customerId,
        dateKey: d.dateKey,
        shift: d.shift,
        expectedMl: d.expectedMl,
        quantityMl: d.quantityMl,
        ratePerLitrePaise: d.ratePerLitrePaise,
        status: d.status,
        notes: d.notes,
        billedInvoiceId: d.billedInvoiceId,
        recordedByUid: actorUid,
        updatedAt: now,
        version: d.version + 1,
        syncState: SyncRecordState.synced,
      );
      batch.set(_farmCol(farmId, 'deliveries').doc(id), synced.toJson());
    }
    await batch.commit();
    _lastSyncedAt = now;
  }

  @override
  Future<List<MonthlyInvoice>> getInvoices(
      String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'invoices')
        .orderBy('periodKey', descending: true)
        .get();
    final now = DateTime.now();
    return snap.docs
        .map((d) => MonthlyInvoice.fromJson(d.data()))
        .map((inv) => inv.copyWith(status: inv.effectiveStatus(now)))
        .toList();
  }

  @override
  Future<MonthlyInvoice> finalizeInvoice({
    required String farmId,
    required String customerId,
    required int year,
    required int month,
    required String actorUid,
  }) async {
    final res = await _callFunction('finalizeMonthlyInvoice', {
      'farmId': farmId,
      'customerId': customerId,
      'year': year,
      'month': month,
    });
    return MonthlyInvoice.fromJson(res);
  }

  @override
  Future<List<MonthlyInvoice>> bulkFinalizeInvoices({
    required String farmId,
    required int year,
    required int month,
    required String actorUid,
  }) async {
    final res = await _callFunction('bulkFinalizeMonthlyInvoices', {
      'farmId': farmId,
      'year': year,
      'month': month,
    });
    final list = (res['invoices'] as List? ?? const [])
        .map((e) => MonthlyInvoice.fromJson(Map<String, dynamic>.from(e as Map)))
        .toList();
    return list;
  }

  @override
  Future<MonthlyInvoice> correctInvoice({
    required String farmId,
    required String invoiceId,
    required String reason,
    required String actorUid,
  }) async {
    final res = await _callFunction('correctMonthlyInvoice', {
      'farmId': farmId,
      'invoiceId': invoiceId,
      'reason': reason,
    });
    return MonthlyInvoice.fromJson(res);
  }

  @override
  Future<List<Payment>> getPayments(String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'payments')
        .orderBy('paymentDate', descending: true)
        .get();
    return snap.docs.map((d) => Payment.fromJson(d.data())).toList();
  }

  @override
  Future<List<PaymentAllocation>> getAllocations(
      String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'payment_allocations').get();
    return snap.docs.map((d) => PaymentAllocation.fromJson(d.data())).toList();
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
    final res = await _callFunction('recordCustomerPayment', {
      'farmId': farmId,
      'customerId': customerId,
      'amountPaise': amountPaise,
      'paymentDate': paymentDate.toIso8601String(),
      'method': method.value,
      'reference': reference,
      'notes': notes,
      'targetInvoiceId': targetInvoiceId,
      'idempotencyKey': idempotencyKey,
    });
    return PaymentResult(
      payment: Payment.fromJson(Map<String, dynamic>.from(res['payment'] as Map)),
      allocations: const [],
      updatedInvoices: const [],
      updatedAdjustments: const [],
      updatedCustomer:
          Customer.fromJson(Map<String, dynamic>.from(res['customer'] as Map)),
      wasDuplicate: (res['wasDuplicate'] as bool?) ?? false,
    );
  }

  @override
  Future<void> reversePayment({
    required String farmId,
    required String paymentId,
    required String reason,
    required String actorUid,
  }) async {
    await _callFunction('reverseCustomerPayment', {
      'farmId': farmId,
      'paymentId': paymentId,
      'reason': reason,
    });
  }

  @override
  Future<List<Expense>> getExpenses(String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'expenses')
        .orderBy('expenseDate', descending: true)
        .get();
    return snap.docs.map((d) => Expense.fromJson(d.data())).toList();
  }

  @override
  Future<Expense> saveExpense({
    required Expense expense,
    required String actorUid,
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    var receiptUrl = expense.receiptUrl;
    if (receiptBytes != null && receiptBytes.isNotEmpty) {
      final ref = _storage.ref(
        'farms/${expense.farmId}/receipts/${expense.id}_${receiptFileName ?? 'receipt'}',
      );
      await ref.putData(receiptBytes);
      receiptUrl = await ref.getDownloadURL();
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
    await _farmCol(expense.farmId, 'expenses').doc(saved.id).set(saved.toJson());
    return saved;
  }

  @override
  Future<List<AuditEvent>> getAuditEvents(
      String farmId, String actorUid) async {
    final snap = await _farmCol(farmId, 'audit_events')
        .orderBy('createdAt', descending: true)
        .limit(200)
        .get();
    return snap.docs.map((d) => AuditEvent.fromJson(d.data())).toList();
  }

  @override
  Future<List<SyncQueueItem>> getSyncQueue(String farmId) => _loadQueue(farmId);

  @override
  Future<SyncStatusSummary> getSyncStatus(String farmId) async {
    final q = await _loadQueue(farmId);
    return SyncStatusSummary(
      pendingCount:
          q.where((e) => e.state == SyncRecordState.pendingSync).length,
      failedCount: q.where((e) => e.state == SyncRecordState.failed).length,
      lastSyncedAt: _lastSyncedAt,
      isOnline: _isOnline,
    );
  }

  @override
  Future<SyncStatusSummary> syncPending(String farmId, String actorUid) async {
    if (!_isOnline) return getSyncStatus(farmId);
    final queue = await _loadQueue(farmId);
    final remaining = <SyncQueueItem>[];
    final now = DateTime.now();

    for (final item in queue) {
      if (item.kind == 'production') {
        final p = MilkProductionEntry.fromJson(item.payload)
            .copyWith(syncState: SyncRecordState.synced);
        await _farmCol(farmId, 'productions').doc(p.id).set(p.toJson());
      } else if (item.kind == 'delivery') {
        final d = CustomerDelivery.fromJson(item.payload);
        final docRef = _farmCol(farmId, 'deliveries').doc(d.id);
        final remote = await docRef.get();
        if (remote.exists && remote.data() != null) {
          final remoteDelivery = CustomerDelivery.fromJson(remote.data()!);
          if (remoteDelivery.status.isConfirmedFinal &&
              remoteDelivery.version > item.baseVersion) {
            remaining.add(item.copyWith(
              state: SyncRecordState.failed,
              errorMessage:
                  'Conflict: confirmed record was updated on another device.',
            ));
            continue;
          }
        }
        await docRef.set(
          d
              .copyWith(
                version: item.baseVersion + 1,
                syncState: SyncRecordState.synced,
              )
              .toJson(),
        );
      }
    }

    await _saveQueue(farmId, remaining);
    if (remaining.isEmpty) _lastSyncedAt = now;
    return getSyncStatus(farmId);
  }
}
