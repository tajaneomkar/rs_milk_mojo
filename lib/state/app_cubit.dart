import 'dart:async';
import 'dart:typed_data';
import 'package:equatable/equatable.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../domain/models/audit_event.dart';
import '../domain/models/cow.dart';
import '../domain/models/customer.dart';
import '../domain/models/customer_delivery.dart';
import '../domain/models/enums.dart';
import '../domain/models/expense.dart';
import '../domain/models/farm.dart';
import '../domain/models/monthly_invoice.dart';
import '../domain/models/payment.dart';
import '../domain/models/user_account.dart';
import '../domain/repositories/auth_repository.dart';
import '../domain/repositories/dairy_repository.dart';
import '../domain/services/billing_engine.dart';

class AppState extends Equatable {
  const AppState({
    this.loading = false,
    this.initializing = true,
    this.user,
    this.farms = const [],
    this.activeFarm,
    this.activeRole = FarmRole.owner,
    this.locale = const Locale('en'),
    this.customers = const [],
    this.cows = const [],
    this.productions = const [],
    this.herdEvents = const [],
    this.deliveries = const [],
    this.adjustments = const [],
    this.invoices = const [],
    this.payments = const [],
    this.allocations = const [],
    this.expenses = const [],
    this.members = const [],
    this.invites = const [],
    this.auditEvents = const [],
    this.syncStatus = const SyncStatusSummary(),
    this.syncQueue = const [],
    this.errorMessage,
    this.infoMessage,
  });

  final bool loading;
  final bool initializing;
  final UserAccount? user;
  final List<Farm> farms;
  final Farm? activeFarm;
  final FarmRole activeRole;
  final Locale locale;

  final List<Customer> customers;
  final List<Cow> cows;
  final List<MilkProductionEntry> productions;
  final List<HerdEvent> herdEvents;
  final List<CustomerDelivery> deliveries;
  final List<LedgerAdjustment> adjustments;
  final List<MonthlyInvoice> invoices;
  final List<Payment> payments;
  final List<PaymentAllocation> allocations;
  final List<Expense> expenses;
  final List<FarmMember> members;
  final List<StaffInvite> invites;
  final List<AuditEvent> auditEvents;
  final SyncStatusSummary syncStatus;
  final List<SyncQueueItem> syncQueue;

  final String? errorMessage;
  final String? infoMessage;

  bool get isAuthenticated => user != null;
  bool get isOwner => activeRole == FarmRole.owner;

  AppState copyWith({
    bool? loading,
    bool? initializing,
    UserAccount? user,
    bool clearUser = false,
    List<Farm>? farms,
    Farm? activeFarm,
    bool clearActiveFarm = false,
    FarmRole? activeRole,
    Locale? locale,
    List<Customer>? customers,
    List<Cow>? cows,
    List<MilkProductionEntry>? productions,
    List<HerdEvent>? herdEvents,
    List<CustomerDelivery>? deliveries,
    List<LedgerAdjustment>? adjustments,
    List<MonthlyInvoice>? invoices,
    List<Payment>? payments,
    List<PaymentAllocation>? allocations,
    List<Expense>? expenses,
    List<FarmMember>? members,
    List<StaffInvite>? invites,
    List<AuditEvent>? auditEvents,
    SyncStatusSummary? syncStatus,
    List<SyncQueueItem>? syncQueue,
    String? errorMessage,
    bool clearError = false,
    String? infoMessage,
    bool clearInfo = false,
  }) {
    return AppState(
      loading: loading ?? this.loading,
      initializing: initializing ?? this.initializing,
      user: clearUser ? null : (user ?? this.user),
      farms: farms ?? this.farms,
      activeFarm: clearActiveFarm ? null : (activeFarm ?? this.activeFarm),
      activeRole: activeRole ?? this.activeRole,
      locale: locale ?? this.locale,
      customers: customers ?? this.customers,
      cows: cows ?? this.cows,
      productions: productions ?? this.productions,
      herdEvents: herdEvents ?? this.herdEvents,
      deliveries: deliveries ?? this.deliveries,
      adjustments: adjustments ?? this.adjustments,
      invoices: invoices ?? this.invoices,
      payments: payments ?? this.payments,
      allocations: allocations ?? this.allocations,
      expenses: expenses ?? this.expenses,
      members: members ?? this.members,
      invites: invites ?? this.invites,
      auditEvents: auditEvents ?? this.auditEvents,
      syncStatus: syncStatus ?? this.syncStatus,
      syncQueue: syncQueue ?? this.syncQueue,
      errorMessage: clearError ? null : errorMessage,
      infoMessage: clearInfo ? null : infoMessage,
    );
  }

  @override
  List<Object?> get props => [
        loading,
        initializing,
        user,
        farms,
        activeFarm,
        activeRole,
        locale,
        customers,
        cows,
        productions,
        herdEvents,
        deliveries,
        adjustments,
        invoices,
        payments,
        allocations,
        expenses,
        members,
        invites,
        auditEvents,
        syncStatus,
        syncQueue,
        errorMessage,
        infoMessage,
      ];
}

class AppCubit extends Cubit<AppState> {
  AppCubit({
    required this.authRepo,
    required this.dairyRepo,
  }) : super(const AppState());

  final AuthRepository authRepo;
  final DairyRepository dairyRepo;

  Future<void> initialize() async {
    emit(state.copyWith(initializing: true, clearError: true));
    try {
      final user = authRepo.currentUser;
      if (user == null) {
        emit(state.copyWith(initializing: false, clearUser: true));
        return;
      }
      await _loadForUser(user);
    } catch (e) {
      emit(state.copyWith(
        initializing: false,
        errorMessage: e.toString(),
      ));
    }
  }

  Future<void> _loadForUser(UserAccount user, {String? preferredFarmId}) async {
    if (user.isDemo) {
      final demoFarm =
          await dairyRepo.ensureDemoFarm(user.uid, user.email);
      final farms = [demoFarm];
      await _selectFarmInternal(user, farms, demoFarm);
      return;
    }

    final farms = await dairyRepo.getUserFarms(user.uid);
    if (farms.isEmpty) {
      emit(state.copyWith(
        initializing: false,
        loading: false,
        user: user,
        farms: const [],
        clearActiveFarm: true,
      ));
      return;
    }

    final chosen = preferredFarmId != null
        ? farms.firstWhere(
            (f) => f.id == preferredFarmId,
            orElse: () => farms.first,
          )
        : farms.first;
    await _selectFarmInternal(user, farms, chosen);
  }

  Future<void> _selectFarmInternal(
    UserAccount user,
    List<Farm> farms,
    Farm farm,
  ) async {
    final uid = user.uid;
    final role = await dairyRepo.getUserRole(farm.id, uid);
    final results = await Future.wait([
      dairyRepo.getCustomers(farm.id, uid),
      dairyRepo.getCows(farm.id, uid),
      dairyRepo.getProductions(farm.id, uid),
      dairyRepo.getHerdEvents(farm.id, uid),
      dairyRepo.getDeliveries(farm.id, uid),
      dairyRepo.getAdjustments(farm.id, uid),
      dairyRepo.getInvoices(farm.id, uid),
      dairyRepo.getPayments(farm.id, uid),
      dairyRepo.getAllocations(farm.id, uid),
      dairyRepo.getExpenses(farm.id, uid),
      dairyRepo.getFarmMembers(farm.id, uid),
      dairyRepo.getStaffInvites(farm.id, uid),
      dairyRepo.getAuditEvents(farm.id, uid),
      dairyRepo.getSyncStatus(farm.id),
      dairyRepo.getSyncQueue(farm.id),
    ]);

    emit(state.copyWith(
      initializing: false,
      loading: false,
      user: user,
      farms: farms,
      activeFarm: farm,
      activeRole: role,
      locale: Locale(farm.languageCode == 'mr' ? 'mr' : 'en'),
      customers: results[0] as List<Customer>,
      cows: results[1] as List<Cow>,
      productions: results[2] as List<MilkProductionEntry>,
      herdEvents: results[3] as List<HerdEvent>,
      deliveries: results[4] as List<CustomerDelivery>,
      adjustments: results[5] as List<LedgerAdjustment>,
      invoices: results[6] as List<MonthlyInvoice>,
      payments: results[7] as List<Payment>,
      allocations: results[8] as List<PaymentAllocation>,
      expenses: results[9] as List<Expense>,
      members: results[10] as List<FarmMember>,
      invites: results[11] as List<StaffInvite>,
      auditEvents: results[12] as List<AuditEvent>,
      syncStatus: results[13] as SyncStatusSummary,
      syncQueue: results[14] as List<SyncQueueItem>,
      clearError: true,
    ));
  }

  Future<void> refreshActiveFarm() async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return;
    await _selectFarmInternal(user, state.farms, farm);
  }

  Future<bool> signIn(String email, String password) async {
    emit(state.copyWith(loading: true, clearError: true, clearInfo: true));
    try {
      final user = await authRepo.signIn(email: email, password: password);
      await _loadForUser(user);
      return true;
    } catch (e) {
      emit(state.copyWith(loading: false, errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> signUp({
    required String email,
    required String password,
    required String displayName,
  }) async {
    emit(state.copyWith(loading: true, clearError: true, clearInfo: true));
    try {
      final user = await authRepo.signUp(
        email: email,
        password: password,
        displayName: displayName,
      );
      await _loadForUser(user);
      return true;
    } catch (e) {
      emit(state.copyWith(loading: false, errorMessage: e.toString()));
      return false;
    }
  }

  Future<void> enterDemoMode() async {
    emit(state.copyWith(loading: true, clearError: true, clearInfo: true));
    try {
      final user = await authRepo.enterDemoAccount();
      await _loadForUser(user);
    } catch (e) {
      emit(state.copyWith(loading: false, errorMessage: e.toString()));
    }
  }

  Future<void> sendVerificationEmail() async {
    try {
      await authRepo.sendEmailVerification();
      final reloaded = await authRepo.reloadUser();
      if (reloaded != null) {
        emit(state.copyWith(
          user: reloaded,
          infoMessage: reloaded.emailVerified
              ? 'Email verified!'
              : 'Verification email sent. Check your inbox, then tap Check Status.',
        ));
      }
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
    }
  }

  Future<void> checkEmailVerified() async {
    try {
      final reloaded = await authRepo.reloadUser();
      if (reloaded != null) {
        emit(state.copyWith(
          user: reloaded,
          infoMessage: reloaded.emailVerified
              ? 'Email verified!'
              : 'Still waiting for email verification.',
        ));
      }
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
    }
  }

  Future<bool> resetPassword(String email) async {
    try {
      await authRepo.sendPasswordResetEmail(email);
      emit(state.copyWith(
        infoMessage: 'Password reset link sent to $email.',
        clearError: true,
      ));
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<void> signOut() async {
    await authRepo.signOut();
    emit(const AppState(initializing: false));
  }

  Future<bool> createFarm({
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
    final user = state.user;
    if (user == null) return false;
    emit(state.copyWith(loading: true, clearError: true));
    try {
      final farm = await dairyRepo.createFarm(
        ownerUid: user.uid,
        ownerEmail: user.email,
        name: name,
        ownerName: ownerName,
        phoneNumber: phoneNumber,
        address: address,
        defaultPricePerLitrePaise: defaultPricePerLitrePaise,
        preferredDueDay: preferredDueDay,
        languageCode: languageCode,
        timeZone: timeZone,
        logoBytes: logoBytes,
        logoFileName: logoFileName,
      );
      await _loadForUser(user, preferredFarmId: farm.id);
      return true;
    } catch (e) {
      emit(state.copyWith(loading: false, errorMessage: e.toString()));
      return false;
    }
  }

  Future<void> switchFarm(Farm farm) async {
    final user = state.user;
    if (user == null) return;
    emit(state.copyWith(loading: true, clearError: true));
    await _selectFarmInternal(user, state.farms, farm);
  }

  Future<void> setLanguage(String languageCode) async {
    final farm = state.activeFarm;
    final user = state.user;
    emit(state.copyWith(locale: Locale(languageCode)));
    if (farm != null && user != null && state.isOwner) {
      try {
        final updated = await dairyRepo.updateFarm(
          farm: farm.copyWith(languageCode: languageCode),
          actorUid: user.uid,
        );
        final updatedFarms =
            state.farms.map((f) => f.id == updated.id ? updated : f).toList();
        emit(state.copyWith(activeFarm: updated, farms: updatedFarms));
      } catch (_) {}
    }
  }

  Future<bool> updateFarmSettings(
    Farm updatedFarm, {
    Uint8List? logoBytes,
    String? logoFileName,
  }) async {
    final user = state.user;
    if (user == null) return false;
    try {
      final saved = await dairyRepo.updateFarm(
        farm: updatedFarm,
        actorUid: user.uid,
        logoBytes: logoBytes,
        logoFileName: logoFileName,
      );
      final farms =
          state.farms.map((f) => f.id == saved.id ? saved : f).toList();
      emit(state.copyWith(
        activeFarm: saved,
        farms: farms,
        locale: Locale(saved.languageCode == 'mr' ? 'mr' : 'en'),
        infoMessage: 'Farm settings saved.',
      ));
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> saveCustomer(
    Customer customer, {
    int? openingBalancePaise,
    DateTime? openingDate,
    String? openingReason,
  }) async {
    final user = state.user;
    if (user == null) return false;
    try {
      await dairyRepo.saveCustomer(customer: customer, actorUid: user.uid);
      if (openingBalancePaise != null && openingBalancePaise != 0) {
        await dairyRepo.addOpeningBalanceOrAdjustment(
          farmId: customer.farmId,
          customerId: customer.id,
          amountPaise: openingBalancePaise,
          effectiveDate: openingDate ?? DateTime.now(),
          reason: (openingReason ?? '').trim().isEmpty
              ? 'Opening balance'
              : openingReason!.trim(),
          actorUid: user.uid,
        );
      }
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> archiveCustomer(String customerId, bool archived) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return false;
    try {
      await dairyRepo.archiveCustomer(
        farmId: farm.id,
        customerId: customerId,
        archived: archived,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> saveCow(Cow cow) async {
    final user = state.user;
    if (user == null) return false;
    try {
      await dairyRepo.saveCow(cow: cow, actorUid: user.uid);
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> saveHerdEvent(HerdEvent event) async {
    final user = state.user;
    if (user == null) return false;
    try {
      await dairyRepo.saveHerdEvent(event: event, actorUid: user.uid);
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> saveProductionBatch(List<MilkProductionEntry> entries) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return false;
    try {
      await dairyRepo.saveProductionBatch(
        farmId: farm.id,
        entries: entries,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> saveDeliveriesBatch(List<CustomerDelivery> deliveries) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return false;
    try {
      await dairyRepo.saveDeliveriesBatch(
        farmId: farm.id,
        deliveries: deliveries,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<MonthlyInvoice?> finalizeInvoice({
    required String customerId,
    required int year,
    required int month,
  }) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return null;
    try {
      final inv = await dairyRepo.finalizeInvoice(
        farmId: farm.id,
        customerId: customerId,
        year: year,
        month: month,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return inv;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return null;
    }
  }

  Future<List<MonthlyInvoice>> bulkFinalizeInvoices({
    required int year,
    required int month,
  }) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return const [];
    try {
      final list = await dairyRepo.bulkFinalizeInvoices(
        farmId: farm.id,
        year: year,
        month: month,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return list;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return const [];
    }
  }

  Future<MonthlyInvoice?> correctInvoice({
    required String invoiceId,
    required String reason,
  }) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return null;
    try {
      final inv = await dairyRepo.correctInvoice(
        farmId: farm.id,
        invoiceId: invoiceId,
        reason: reason,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return inv;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return null;
    }
  }

  Future<PaymentResult?> recordPayment({
    required String customerId,
    required int amountPaise,
    required DateTime paymentDate,
    required PaymentMethod method,
    required String reference,
    required String notes,
    String? targetInvoiceId,
    required String idempotencyKey,
  }) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return null;
    try {
      final res = await dairyRepo.recordPayment(
        farmId: farm.id,
        customerId: customerId,
        amountPaise: amountPaise,
        paymentDate: paymentDate,
        method: method,
        reference: reference,
        notes: notes,
        targetInvoiceId: targetInvoiceId,
        idempotencyKey: idempotencyKey,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return res;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return null;
    }
  }

  Future<bool> reversePayment({
    required String paymentId,
    required String reason,
  }) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return false;
    try {
      await dairyRepo.reversePayment(
        farmId: farm.id,
        paymentId: paymentId,
        reason: reason,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> saveExpense(
    Expense expense, {
    Uint8List? receiptBytes,
    String? receiptFileName,
  }) async {
    final user = state.user;
    if (user == null) return false;
    try {
      await dairyRepo.saveExpense(
        expense: expense,
        actorUid: user.uid,
        receiptBytes: receiptBytes,
        receiptFileName: receiptFileName,
      );
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<bool> inviteStaff({
    required String email,
    required FarmRole role,
  }) async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return false;
    try {
      await dairyRepo.inviteStaff(
        farmId: farm.id,
        email: email,
        role: role,
        actorUid: user.uid,
      );
      await refreshActiveFarm();
      return true;
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
      return false;
    }
  }

  Future<void> setOnlineStatus(bool online) async {
    dairyRepo.setOnlineStatus(online);
    final farm = state.activeFarm;
    if (farm != null) {
      final status = await dairyRepo.getSyncStatus(farm.id);
      emit(state.copyWith(syncStatus: status));
      if (online && status.pendingCount > 0 && state.user != null) {
        await syncPending();
      }
    }
  }

  Future<void> syncPending() async {
    final user = state.user;
    final farm = state.activeFarm;
    if (user == null || farm == null) return;
    try {
      await dairyRepo.syncPending(farm.id, user.uid);
      await refreshActiveFarm();
    } catch (e) {
      emit(state.copyWith(errorMessage: e.toString()));
    }
  }

  void clearMessages() {
    emit(state.copyWith(clearError: true, clearInfo: true));
  }

  /// Helper to compute draft preview for any customer & period from current state.
  MonthlyInvoice buildDraftForCustomer(Customer customer, int year, int month) {
    final farm = state.activeFarm!;
    return BillingEngine.buildDraftInvoice(
      farmId: farm.id,
      customer: customer,
      year: year,
      month: month,
      preferredDueDay: farm.preferredDueDay,
      allCustomerDeliveries: state.deliveries,
      allCustomerInvoices: state.invoices,
      allCustomerAdjustments: state.adjustments,
      draftInvoiceNumber:
          'DRAFT-${year.toString().padLeft(4, '0')}${month.toString().padLeft(2, '0')}-${customer.customerNumber.isNotEmpty ? customer.customerNumber : customer.id.substring(0, 4)}',
    );
  }
}
