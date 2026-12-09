import '../../core/utils/dairy_math.dart';
import '../models/audit_event.dart';
import '../models/cow.dart';
import '../models/customer.dart';
import '../models/customer_delivery.dart';
import '../models/enums.dart';
import '../models/expense.dart';
import '../models/farm.dart';
import '../models/monthly_invoice.dart';
import '../models/payment.dart';
import 'billing_engine.dart';

class FarmSeedBundle {
  const FarmSeedBundle({
    required this.farm,
    required this.members,
    required this.customers,
    required this.cows,
    required this.productions,
    required this.herdEvents,
    required this.deliveries,
    required this.adjustments,
    required this.invoices,
    required this.payments,
    required this.allocations,
    required this.expenses,
    required this.auditEvents,
  });

  final Farm farm;
  final List<FarmMember> members;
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
  final List<AuditEvent> auditEvents;
}

/// Generates realistic fictional data for the Demo Farm:
/// - 14 cows (HF, Jersey, Gir, Sahiwal) with 30 days of AM/PM yields + herd events
/// - 8 customers across 3 routes with 13 months of historical deliveries, invoices & payments
/// - Realistic partial payments, paid invoices, overdue bills, and farm expenses
class DemoDataSeed {
  DemoDataSeed._();

  static FarmSeedBundle build({
    required String ownerUid,
    required String ownerEmail,
    DateTime? referenceNow,
  }) {
    final now = referenceNow ?? DateTime.now();
    final farmId = 'demo_farm_1';
    final created = DateTime(now.year - 1, now.month, 1);

    final farm = Farm(
      id: farmId,
      name: 'Sahyadri Gokul Dairy Farm (Demo)',
      ownerUid: ownerUid,
      ownerName: 'Rajesh Patil',
      phoneNumber: '+91 98230 11223',
      address: 'Baramati Road, Taluka Indapur, Pune',
      defaultPricePerLitrePaise: 6500, // Rs 65/L
      preferredDueDay: 5,
      languageCode: 'en',
      timeZone: 'Asia/Kolkata',
      isDemo: true,
      createdAt: created,
    );

    final members = [
      FarmMember(
        uid: ownerUid,
        farmId: farmId,
        email: ownerEmail,
        displayName: 'Rajesh Patil',
        role: FarmRole.owner,
        joinedAt: created,
      ),
      FarmMember(
        uid: 'demo_staff_1',
        farmId: farmId,
        email: 'mahesh.staff@dairyledger.demo',
        displayName: 'Mahesh Shinde',
        role: FarmRole.staff,
        joinedAt: created.add(const Duration(days: 3)),
      ),
    ];

    final cowSpecs = [
      ('DL-101', 'Gauri', 'HF Cross', CowStatus.lactating, 9500, 8200),
      ('DL-102', 'Lakshmi', 'Gir', CowStatus.lactating, 6200, 5400),
      ('DL-103', 'Kaveri', 'Jersey', CowStatus.lactating, 7800, 6900),
      ('DL-104', 'Radha', 'HF Cross', CowStatus.lactating, 10200, 8800),
      ('DL-105', 'Nandini', 'Sahiwal', CowStatus.lactating, 6500, 5800),
      ('DL-106', 'Ganga', 'HF Cross', CowStatus.lactating, 8900, 7600),
      ('DL-107', 'Yamuna', 'Jersey', CowStatus.lactating, 7400, 6300),
      ('DL-108', 'Saraswati', 'Gir', CowStatus.lactating, 5900, 5100),
      ('DL-109', 'Tulasi', 'HF Cross', CowStatus.lactating, 9100, 7900),
      ('DL-110', 'Chameli', 'Jersey', CowStatus.lactating, 7100, 6100),
      ('DL-111', 'Bholi', 'Sahiwal', CowStatus.lactating, 6000, 5300),
      ('DL-112', 'Moti', 'HF Cross', CowStatus.lactating, 8600, 7400),
      ('DL-113', 'Kalyani', 'Gir', CowStatus.pregnant, 0, 0),
      ('DL-114', 'Tara', 'Jersey', CowStatus.dry, 0, 0),
    ];

    final cows = <Cow>[];
    for (var i = 0; i < cowSpecs.length; i++) {
      final s = cowSpecs[i];
      cows.add(Cow(
        id: 'cow_${i + 1}',
        farmId: farmId,
        earTag: s.$1,
        name: s.$2,
        breed: s.$3,
        status: s.$4,
        notes: s.$4 == CowStatus.pregnant ? 'Expected calving next month' : '',
        createdAt: created,
      ));
    }

    final productions = <MilkProductionEntry>[];
    final today = DateTime(now.year, now.month, now.day);
    for (var dOffset = 14; dOffset >= 0; dOffset--) {
      final dt = today.subtract(Duration(days: dOffset));
      final dKey = DairyMath.dateKey(dt);
      for (var i = 0; i < cows.length; i++) {
        final spec = cowSpecs[i];
        if (spec.$5 == 0) continue;
        final jitter = ((dOffset + i) % 3 - 1) * 250;
        productions.add(MilkProductionEntry(
          id: MilkProductionEntry.makeId(cows[i].id, dKey, MilkShift.morning),
          farmId: farmId,
          cowId: cows[i].id,
          dateKey: dKey,
          shift: MilkShift.morning,
          quantityMl: spec.$5 + jitter,
          recordedByUid: ownerUid,
          updatedAt: dt.add(const Duration(hours: 7)),
        ));
        if (dOffset > 0 || now.hour >= 17) {
          productions.add(MilkProductionEntry(
            id: MilkProductionEntry.makeId(cows[i].id, dKey, MilkShift.evening),
            farmId: farmId,
            cowId: cows[i].id,
            dateKey: dKey,
            shift: MilkShift.evening,
            quantityMl: spec.$6 + jitter,
            recordedByUid: ownerUid,
            updatedAt: dt.add(const Duration(hours: 18)),
          ));
        }
      }
    }

    final herdEvents = [
      HerdEvent(
        id: 'he_1',
        farmId: farmId,
        cowId: 'cow_13',
        type: HerdEventType.calving,
        eventDate: today.subtract(const Duration(days: 20)),
        followUpDate: today.add(const Duration(days: 10)),
        notes: 'Pre-calving mineral supplement started',
        createdByUid: ownerUid,
        createdAt: created,
      ),
      HerdEvent(
        id: 'he_2',
        farmId: farmId,
        cowId: 'cow_1',
        type: HerdEventType.vaccination,
        eventDate: today.subtract(const Duration(days: 5)),
        followUpDate: today.add(const Duration(days: 175)),
        notes: 'FMD booster dose completed',
        completed: true,
        createdByUid: ownerUid,
        createdAt: created,
      ),
      HerdEvent(
        id: 'he_3',
        farmId: farmId,
        cowId: 'cow_4',
        type: HerdEventType.breeding,
        eventDate: today.subtract(const Duration(days: 12)),
        followUpDate: today.add(const Duration(days: 9)),
        notes: 'AI done; pregnancy check scheduled',
        createdByUid: ownerUid,
        createdAt: created,
      ),
    ];

    final customerSpecs = [
      ('C-001', 'Deshmukh Family', '9822100001', '9822100001', 'Shivaji Nagar', 'Route A - Town', 2000, 1000, DeliverySchedule.both, 6500),
      ('C-002', 'Anand Sweet Mart', '9822100002', '9822100002', 'Main Bazaar', 'Route A - Town', 10000, 5000, DeliverySchedule.both, 6200),
      ('C-003', 'Dr. Kulkarni Clinic', '9822100003', '9822100003', 'Station Road', 'Route A - Town', 3000, 0, DeliverySchedule.morning, 6800),
      ('C-004', 'Jadhav Residence', '9822100004', '9822100004', 'Vidya Nagar', 'Route B - East', 1500, 1000, DeliverySchedule.both, 6500),
      ('C-005', 'Hotel Sahyadri', '9822100005', '9822100005', 'Highway Chowk', 'Route B - East', 12000, 8000, DeliverySchedule.both, 6000),
      ('C-006', 'More Household', '9822100006', '9822100006', 'Ganesh Colony', 'Route C - West', 1000, 500, DeliverySchedule.both, 6500),
      ('C-007', 'Pawar Tea & Snacks', '9822100007', '9822100007', 'Market Yard', 'Route C - West', 5000, 3000, DeliverySchedule.both, 6300),
      ('C-008', 'Bhosale Hostel', '9822100008', '9822100008', 'College Road', 'Route B - East', 8000, 4000, DeliverySchedule.both, 6200),
    ];

    final customers = <Customer>[];
    for (var i = 0; i < customerSpecs.length; i++) {
      final c = customerSpecs[i];
      customers.add(Customer(
        id: 'cust_${i + 1}',
        farmId: farmId,
        customerNumber: c.$1,
        name: c.$2,
        phone: c.$3,
        whatsappNumber: c.$4,
        address: c.$5,
        route: c.$6,
        defaultMorningMl: c.$7,
        defaultEveningMl: c.$8,
        schedule: c.$9,
        pricePerLitrePaise: c.$10,
        createdAt: created,
      ));
    }

    // Generate 13 months of historical deliveries (12 closed months + current month)
    final deliveries = <CustomerDelivery>[];
    final invoices = <MonthlyInvoice>[];
    final payments = <Payment>[];
    final allocations = <PaymentAllocation>[];
    final adjustments = <LedgerAdjustment>[];

    // Generate past 12 months + current month up to yesterday (confirmed) and today (draft for morning)
    for (var mOffset = 12; mOffset >= 0; mOffset--) {
      final monthDate = DateTime(now.year, now.month - mOffset, 1);
      final yr = monthDate.year;
      final mo = monthDate.month;
      final daysInMo = DairyMath.daysInMonth(yr, mo);
      final maxDay = mOffset == 0 ? (now.day - 1).clamp(0, daysInMo) : daysInMo;

      for (var day = 1; day <= maxDay; day++) {
        final dt = DateTime(yr, mo, day);
        final dKey = DairyMath.dateKey(dt);
        for (var ci = 0; ci < customers.length; ci++) {
          final cust = customers[ci];
          // Occasional skip on 15th for household realism
          final isSkip = day == 15 && ci == 3;
          if (cust.defaultMorningMl > 0) {
            deliveries.add(CustomerDelivery(
              id: CustomerDelivery.makeId(cust.id, dKey, MilkShift.morning),
              farmId: farmId,
              customerId: cust.id,
              dateKey: dKey,
              shift: MilkShift.morning,
              expectedMl: cust.defaultMorningMl,
              quantityMl: isSkip ? 0 : cust.defaultMorningMl,
              ratePerLitrePaise: cust.pricePerLitrePaise,
              status: isSkip ? DeliveryStatus.skipped : DeliveryStatus.delivered,
              recordedByUid: ownerUid,
              updatedAt: dt.add(const Duration(hours: 8)),
            ));
          }
          if (cust.defaultEveningMl > 0) {
            deliveries.add(CustomerDelivery(
              id: CustomerDelivery.makeId(cust.id, dKey, MilkShift.evening),
              farmId: farmId,
              customerId: cust.id,
              dateKey: dKey,
              shift: MilkShift.evening,
              expectedMl: cust.defaultEveningMl,
              quantityMl: isSkip ? 0 : cust.defaultEveningMl,
              ratePerLitrePaise: cust.pricePerLitrePaise,
              status: isSkip ? DeliveryStatus.skipped : DeliveryStatus.delivered,
              recordedByUid: ownerUid,
              updatedAt: dt.add(const Duration(hours: 19)),
            ));
          }
        }
      }

      // Finalize closed months (mOffset >= 1)
      if (mOffset >= 1) {
        final pKey = DairyMath.periodKey(yr, mo);
        for (var ci = 0; ci < customers.length; ci++) {
          final cust = customers[ci];
          final custInvs = invoices.where((i) => i.customerId == cust.id).toList();
          final draft = BillingEngine.buildDraftInvoice(
            farmId: farmId,
            customer: cust,
            year: yr,
            month: mo,
            preferredDueDay: farm.preferredDueDay,
            allCustomerDeliveries: deliveries,
            allCustomerInvoices: custInvs,
            allCustomerAdjustments: adjustments,
            draftInvoiceNumber:
                'DL-${yr}${mo.toString().padLeft(2, '0')}-${(ci + 1).toString().padLeft(3, '0')}',
            now: DateTime(yr, mo, daysInMo, 21),
          );

          final finalized = draft.copyWith(
            status: InvoiceStatus.unpaid,
            finalizedByUid: ownerUid,
            finalizedAt: DateTime(yr, mo, daysInMo, 21),
          );
          invoices.add(finalized);

          // Mark deliveries as billed
          for (var di = 0; di < deliveries.length; di++) {
            final d = deliveries[di];
            if (d.customerId == cust.id &&
                d.periodKey == pKey &&
                d.status.isBillable) {
              deliveries[di] = d.copyWith(billedInvoiceId: finalized.id);
            }
          }

          // Pay older months completely; leave last month partially paid / overdue for realism
          final shouldPayFull = mOffset >= 2;
          final shouldPayPartial = mOffset == 1 && ci % 2 == 0;
          final payAmount = shouldPayFull
              ? finalized.netCurrentChargesPaise
              : (shouldPayPartial ? finalized.netCurrentChargesPaise ~/ 2 : 0);

          if (payAmount > 0) {
            final payDate = BillingEngine.computeDueDate(yr, mo, 4);
            final result = BillingEngine.allocatePayment(
              paymentId: 'pay_${pKey}_${cust.id}',
              farmId: farmId,
              customer: cust,
              amountPaise: payAmount,
              paymentDate: payDate,
              method: ci.isEven ? PaymentMethod.upi : PaymentMethod.cash,
              reference: ci.isEven ? 'UPI-${yr}${mo}-${ci + 1}' : '',
              notes: 'Demo settlement',
              targetInvoiceId: finalized.id,
              idempotencyKey: 'seed_${pKey}_${cust.id}',
              recordedByUid: ownerUid,
              existingInvoices: invoices,
              existingAdjustments: adjustments,
              existingPayments: payments,
              now: payDate,
            );
            payments.add(result.payment);
            allocations.addAll(result.allocations);
            for (final uInv in result.updatedInvoices) {
              final idx = invoices.indexWhere((x) => x.id == uInv.id);
              if (idx >= 0) invoices[idx] = uInv;
            }
          }
        }
      }
    }

    // Recompute effective status for all finalized invoices relative to `now`
    for (var i = 0; i < invoices.length; i++) {
      invoices[i] = invoices[i].copyWith(status: invoices[i].effectiveStatus(now));
    }

    final expenses = [
      Expense(
        id: 'exp_1',
        farmId: farmId,
        amountPaise: 2450000, // Rs 24,500
        expenseDate: DateTime(now.year, now.month, 1),
        category: ExpenseCategory.feed,
        notes: 'Green fodder & cattle feed bags',
        recordedByUid: ownerUid,
        createdAt: DateTime(now.year, now.month, 1),
      ),
      Expense(
        id: 'exp_2',
        farmId: farmId,
        amountPaise: 320000, // Rs 3,200
        expenseDate: DateTime(now.year, now.month, 3),
        category: ExpenseCategory.veterinary,
        notes: 'Routine mineral mix & vet checkup',
        recordedByUid: ownerUid,
        createdAt: DateTime(now.year, now.month, 3),
      ),
      Expense(
        id: 'exp_3',
        farmId: farmId,
        amountPaise: 1200000, // Rs 12,000
        expenseDate: DateTime(now.year, now.month, 2),
        category: ExpenseCategory.labour,
        notes: 'Milking & delivery helper advance',
        recordedByUid: ownerUid,
        createdAt: DateTime(now.year, now.month, 2),
      ),
      Expense(
        id: 'exp_4',
        farmId: farmId,
        amountPaise: 280000, // Rs 2,800
        expenseDate: DateTime(now.year, now.month, 4),
        category: ExpenseCategory.transport,
        notes: 'Morning bike delivery fuel',
        recordedByUid: ownerUid,
        createdAt: DateTime(now.year, now.month, 4),
      ),
    ];

    final auditEvents = [
      AuditEvent(
        id: 'aud_1',
        farmId: farmId,
        action: 'demo_seed',
        entityType: 'farm',
        entityId: farmId,
        actorUid: ownerUid,
        summary: 'Demo farm initialized with 14 cows and 12 months of history',
        createdAt: now,
      ),
    ];

    return FarmSeedBundle(
      farm: farm,
      members: members,
      customers: customers,
      cows: cows,
      productions: productions,
      herdEvents: herdEvents,
      deliveries: deliveries,
      adjustments: adjustments,
      invoices: invoices,
      payments: payments,
      allocations: allocations,
      expenses: expenses,
      auditEvents: auditEvents,
    );
  }
}
