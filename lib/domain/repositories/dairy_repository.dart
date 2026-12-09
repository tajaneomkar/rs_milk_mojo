import 'dart:typed_data';
import '../models/audit_event.dart';
import '../models/cow.dart';
import '../models/customer.dart';
import '../models/customer_delivery.dart';
import '../models/enums.dart';
import '../models/expense.dart';
import '../models/farm.dart';
import '../models/monthly_invoice.dart';
import '../models/payment.dart';
import '../services/billing_engine.dart';

abstract class DairyRepository {
  // Farm & Membership
  Future<List<Farm>> getUserFarms(String uid);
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
  });
  Future<Farm> updateFarm({
    required Farm farm,
    required String actorUid,
    Uint8List? logoBytes,
    String? logoFileName,
  });
  Future<List<FarmMember>> getFarmMembers(String farmId, String actorUid);
  Future<FarmRole> getUserRole(String farmId, String uid);
  Future<List<StaffInvite>> getStaffInvites(String farmId, String actorUid);
  Future<StaffInvite> inviteStaff({
    required String farmId,
    required String email,
    required FarmRole role,
    required String actorUid,
  });
  Future<void> updateMemberRole({
    required String farmId,
    required String targetUid,
    required FarmRole role,
    required String actorUid,
  });
  Future<void> removeMember({
    required String farmId,
    required String targetUid,
    required String actorUid,
  });

  // Demo Farm
  Future<Farm> ensureDemoFarm(String ownerUid, String ownerEmail);

  // Customers & Adjustments
  Future<List<Customer>> getCustomers(String farmId, String actorUid,
      {bool includeArchived = true});
  Future<Customer> saveCustomer({
    required Customer customer,
    required String actorUid,
  });
  Future<Customer> archiveCustomer({
    required String farmId,
    required String customerId,
    required bool archived,
    required String actorUid,
  });
  Future<List<LedgerAdjustment>> getAdjustments(String farmId, String actorUid);
  Future<LedgerAdjustment> addOpeningBalanceOrAdjustment({
    required String farmId,
    required String customerId,
    required int amountPaise,
    required DateTime effectiveDate,
    required String reason,
    required String actorUid,
    String kind = 'opening_balance',
  });

  // Cows, Production & Herd Events
  Future<List<Cow>> getCows(String farmId, String actorUid);
  Future<Cow> saveCow({required Cow cow, required String actorUid});
  Future<List<MilkProductionEntry>> getProductions(
      String farmId, String actorUid);
  Future<void> saveProductionBatch({
    required String farmId,
    required List<MilkProductionEntry> entries,
    required String actorUid,
  });
  Future<List<HerdEvent>> getHerdEvents(String farmId, String actorUid);
  Future<HerdEvent> saveHerdEvent({
    required HerdEvent event,
    required String actorUid,
  });

  // Deliveries
  Future<List<CustomerDelivery>> getDeliveries(String farmId, String actorUid);
  Future<void> saveDeliveriesBatch({
    required String farmId,
    required List<CustomerDelivery> deliveries,
    required String actorUid,
  });

  // Billing & Invoices (Owner only for finalization & corrections; connection required)
  Future<List<MonthlyInvoice>> getInvoices(String farmId, String actorUid);
  Future<MonthlyInvoice> finalizeInvoice({
    required String farmId,
    required String customerId,
    required int year,
    required int month,
    required String actorUid,
  });
  Future<List<MonthlyInvoice>> bulkFinalizeInvoices({
    required String farmId,
    required int year,
    required int month,
    required String actorUid,
  });
  Future<MonthlyInvoice> correctInvoice({
    required String farmId,
    required String invoiceId,
    required String reason,
    required String actorUid,
  });

  // Payments & Allocations (Owner only; connection required)
  Future<List<Payment>> getPayments(String farmId, String actorUid);
  Future<List<PaymentAllocation>> getAllocations(String farmId, String actorUid);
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
  });
  Future<void> reversePayment({
    required String farmId,
    required String paymentId,
    required String reason,
    required String actorUid,
  });

  // Expenses
  Future<List<Expense>> getExpenses(String farmId, String actorUid);
  Future<Expense> saveExpense({
    required Expense expense,
    required String actorUid,
    Uint8List? receiptBytes,
    String? receiptFileName,
  });

  // Audit & Sync
  Future<List<AuditEvent>> getAuditEvents(String farmId, String actorUid);
  Future<SyncStatusSummary> getSyncStatus(String farmId);
  Future<List<SyncQueueItem>> getSyncQueue(String farmId);
  Future<SyncStatusSummary> syncPending(String farmId, String actorUid);
  void setOnlineStatus(bool isOnline);
  bool get isOnline;
}
