import '../../core/utils/dairy_math.dart';
import '../models/customer.dart';
import '../models/customer_delivery.dart';
import '../models/enums.dart';
import '../models/monthly_invoice.dart';
import '../models/payment.dart';

class LiveBillSummary {
  const LiveBillSummary({
    required this.invoice,
    required this.earlierUnpaidBills,
    required this.earlierOpenAdjustments,
    required this.earlierUnpaidTotalPaise,
    required this.currentBillChargesPaise,
    required this.paymentsAppliedToCurrentPaise,
    required this.amountPayablePaise,
    required this.customerAvailableCreditPaise,
  });

  final MonthlyInvoice invoice;
  final List<MonthlyInvoice> earlierUnpaidBills;
  final List<LedgerAdjustment> earlierOpenAdjustments;
  final int earlierUnpaidTotalPaise;
  final int currentBillChargesPaise;
  final int paymentsAppliedToCurrentPaise;
  final int amountPayablePaise;
  final int customerAvailableCreditPaise;
}

class CustomerAccountOverview {
  const CustomerAccountOverview({
    required this.currentMonthLitresMl,
    required this.currentMonthChargesPaise,
    required this.totalOutstandingPaise,
    required this.availableCreditPaise,
    required this.lastPayment,
    required this.openInvoices,
  });

  final int currentMonthLitresMl;
  final int currentMonthChargesPaise;
  final int totalOutstandingPaise;
  final int availableCreditPaise;
  final Payment? lastPayment;
  final List<MonthlyInvoice> openInvoices;
}

class PaymentResult {
  const PaymentResult({
    required this.payment,
    required this.allocations,
    required this.updatedInvoices,
    required this.updatedAdjustments,
    required this.updatedCustomer,
    this.creditAdjustment,
    required this.wasDuplicate,
  });

  final Payment payment;
  final List<PaymentAllocation> allocations;
  final List<MonthlyInvoice> updatedInvoices;
  final List<LedgerAdjustment> updatedAdjustments;
  final Customer updatedCustomer;
  final LedgerAdjustment? creditAdjustment;
  final bool wasDuplicate;
}

/// Deterministic, integer-paise billing, carry-forward, and payment allocation engine.
class BillingEngine {
  const BillingEngine._();

  static DateTime computeDueDate(int year, int month, int preferredDueDay) {
    final nextMonth = month == 12 ? 1 : month + 1;
    final nextYear = month == 12 ? year + 1 : year;
    final maxDay = DairyMath.daysInMonth(nextYear, nextMonth);
    final clampedDay = preferredDueDay.clamp(1, maxDay);
    return DateTime(nextYear, nextMonth, clampedDay);
  }

  /// Builds a draft preview for [customer] in [year]-[month] without persisting.
  static MonthlyInvoice buildDraftInvoice({
    required String farmId,
    required Customer customer,
    required int year,
    required int month,
    required int preferredDueDay,
    required List<CustomerDelivery> allCustomerDeliveries,
    required List<MonthlyInvoice> allCustomerInvoices,
    required List<LedgerAdjustment> allCustomerAdjustments,
    required String draftInvoiceNumber,
    DateTime? now,
  }) {
    final currentTime = now ?? DateTime.now();
    final periodKey = DairyMath.periodKey(year, month);

    final billableDeliveries = allCustomerDeliveries
        .where((d) =>
            d.customerId == customer.id &&
            d.periodKey == periodKey &&
            d.status.isBillable)
        .toList()
      ..sort((a, b) {
        final dateCmp = a.dateKey.compareTo(b.dateKey);
        if (dateCmp != 0) return dateCmp;
        return a.shift == MilkShift.morning ? -1 : 1;
      });

    var totalMl = 0;
    var milkChargesPaise = 0;
    final lineItems = <InvoiceLineItem>[];

    for (final d in billableDeliveries) {
      final linePaise = d.lineChargePaise;
      totalMl += d.quantityMl;
      milkChargesPaise += linePaise;
      lineItems.add(
        InvoiceLineItem(
          dateKey: d.dateKey,
          shift: d.shift,
          quantityMl: d.quantityMl,
          ratePerLitrePaise: d.ratePerLitrePaise,
          amountPaise: linePaise,
          deliveryId: d.id,
        ),
      );
    }

    final periodAdjustments = allCustomerAdjustments
        .where((a) =>
            !a.reversed &&
            a.customerId == customer.id &&
            a.periodKey == periodKey &&
            a.kind != 'advance_credit')
        .toList();
    final adjustmentsPaise =
        periodAdjustments.fold<int>(0, (sum, a) => sum + a.amountPaise);

    // Previous unpaid invoices & earlier open debit adjustments (carry-forward display only)
    final earlierOpenBills = allCustomerInvoices
        .where((inv) =>
            inv.customerId == customer.id &&
            inv.status != InvoiceStatus.draft &&
            inv.periodKey.compareTo(periodKey) < 0 &&
            inv.remainingPaise > 0)
        .toList()
      ..sort((a, b) => a.periodKey.compareTo(b.periodKey));

    final earlierOpenAdjustments = allCustomerAdjustments
        .where((a) =>
            !a.reversed &&
            a.customerId == customer.id &&
            a.periodKey.compareTo(periodKey) < 0 &&
            a.amountPaise > 0 &&
            a.remainingPaise > 0)
        .toList();

    final prevBillsRefs = earlierOpenBills
        .map((inv) => PreviousBillRef(
              invoiceId: inv.id,
              invoiceNumber: inv.invoiceNumber,
              periodKey: inv.periodKey,
              outstandingPaise: inv.remainingPaise,
            ))
        .toList();

    final prevBillsPaise =
        prevBillsRefs.fold<int>(0, (sum, r) => sum + r.outstandingPaise);
    final prevAdjPaise =
        earlierOpenAdjustments.fold<int>(0, (sum, a) => sum + a.remainingPaise);
    final prevTotalPaise = prevBillsPaise + prevAdjPaise;

    final dueDay = customer.billingDueDay ?? preferredDueDay;
    final dueDate = computeDueDate(year, month, dueDay);

    return MonthlyInvoice(
      id: MonthlyInvoice.makeId(customer.id, periodKey),
      farmId: farmId,
      customerId: customer.id,
      customerNameSnapshot: customer.name,
      periodKey: periodKey,
      invoiceNumber: draftInvoiceNumber,
      issueDate: currentTime,
      dueDate: dueDate,
      totalLitresMl: totalMl,
      newMilkChargesPaise: milkChargesPaise,
      adjustmentsPaise: adjustmentsPaise,
      previousBalanceSnapshotPaise: prevTotalPaise,
      snapshotTotalDuePaise: prevTotalPaise + milkChargesPaise + adjustmentsPaise,
      paidPaise: 0,
      status: InvoiceStatus.draft,
      lineItems: lineItems,
      previousBillsSnapshot: prevBillsRefs,
    );
  }

  /// Computes live carry-forward summary for a finalized [invoice] at any moment.
  static LiveBillSummary computeLiveSummary({
    required MonthlyInvoice invoice,
    required Customer customer,
    required List<MonthlyInvoice> allCustomerInvoices,
    required List<LedgerAdjustment> allCustomerAdjustments,
  }) {
    final earlierUnpaidBills = allCustomerInvoices
        .where((inv) =>
            inv.customerId == invoice.customerId &&
            inv.status != InvoiceStatus.draft &&
            inv.periodKey.compareTo(invoice.periodKey) < 0 &&
            inv.remainingPaise > 0)
        .toList()
      ..sort((a, b) => a.periodKey.compareTo(b.periodKey));

    final earlierOpenAdjustments = allCustomerAdjustments
        .where((a) =>
            !a.reversed &&
            a.customerId == invoice.customerId &&
            a.periodKey.compareTo(invoice.periodKey) < 0 &&
            a.amountPaise > 0 &&
            a.remainingPaise > 0)
        .toList()
      ..sort((a, b) => a.effectiveDate.compareTo(b.effectiveDate));

    final earlierTotal = earlierUnpaidBills.fold<int>(
          0,
          (sum, b) => sum + b.remainingPaise,
        ) +
        earlierOpenAdjustments.fold<int>(
          0,
          (sum, a) => sum + a.remainingPaise,
        );

    final currentCharges = invoice.netCurrentChargesPaise;
    final paidApplied = invoice.paidPaise;
    final rawPayable = earlierTotal + currentCharges - paidApplied;
    final payable = rawPayable < 0 ? 0 : rawPayable;

    return LiveBillSummary(
      invoice: invoice,
      earlierUnpaidBills: earlierUnpaidBills,
      earlierOpenAdjustments: earlierOpenAdjustments,
      earlierUnpaidTotalPaise: earlierTotal,
      currentBillChargesPaise: currentCharges,
      paymentsAppliedToCurrentPaise: paidApplied,
      amountPayablePaise: payable,
      customerAvailableCreditPaise: customer.creditBalancePaise,
    );
  }

  /// Computes customer profile top summary: current month usage, live outstanding, last payment.
  static CustomerAccountOverview computeCustomerOverview({
    required Customer customer,
    required int currentYear,
    required int currentMonth,
    required List<CustomerDelivery> deliveries,
    required List<MonthlyInvoice> invoices,
    required List<LedgerAdjustment> adjustments,
    required List<Payment> payments,
  }) {
    final currentPeriod = DairyMath.periodKey(currentYear, currentMonth);
    final monthDeliveries = deliveries.where((d) =>
        d.customerId == customer.id &&
        d.periodKey == currentPeriod &&
        d.status.isBillable);

    var monthMl = 0;
    var monthCharges = 0;
    for (final d in monthDeliveries) {
      monthMl += d.quantityMl;
      monthCharges += d.lineChargePaise;
    }

    final openInvoices = invoices
        .where((inv) =>
            inv.customerId == customer.id &&
            inv.status != InvoiceStatus.draft &&
            inv.remainingPaise > 0)
        .toList()
      ..sort((a, b) => a.periodKey.compareTo(b.periodKey));

    final openDebits = adjustments
        .where((a) =>
            !a.reversed &&
            a.customerId == customer.id &&
            a.amountPaise > 0 &&
            a.remainingPaise > 0)
        .fold<int>(0, (sum, a) => sum + a.remainingPaise);

    final invoiceOutstanding =
        openInvoices.fold<int>(0, (sum, inv) => sum + inv.remainingPaise);

    final rawOutstanding =
        invoiceOutstanding + openDebits - customer.creditBalancePaise;
    final totalOutstanding = rawOutstanding < 0 ? 0 : rawOutstanding;

    final activePayments = payments
        .where((p) => !p.reversed && p.customerId == customer.id)
        .toList()
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

    return CustomerAccountOverview(
      currentMonthLitresMl: monthMl,
      currentMonthChargesPaise: monthCharges,
      totalOutstandingPaise: totalOutstanding,
      availableCreditPaise: customer.creditBalancePaise,
      lastPayment: activePayments.isEmpty ? null : activePayments.first,
      openInvoices: openInvoices,
    );
  }

  /// Allocates a payment to [targetInvoiceId] (if given) and/or oldest open invoices/adjustments.
  /// Any excess beyond all open balances is stored as explicit customer credit.
  static PaymentResult allocatePayment({
    required String paymentId,
    required String farmId,
    required Customer customer,
    required int amountPaise,
    required DateTime paymentDate,
    required PaymentMethod method,
    required String reference,
    required String notes,
    required String? targetInvoiceId,
    required String idempotencyKey,
    required String recordedByUid,
    required List<MonthlyInvoice> existingInvoices,
    required List<LedgerAdjustment> existingAdjustments,
    required List<Payment> existingPayments,
    DateTime? now,
  }) {
    if (amountPaise <= 0) {
      throw ArgumentError('Payment amount must be positive.');
    }

    // Idempotency protection: prevent duplicate payments on double-tap or retry
    for (final p in existingPayments) {
      if (p.idempotencyKey == idempotencyKey && p.customerId == customer.id) {
        return PaymentResult(
          payment: p,
          allocations: const [],
          updatedInvoices: const [],
          updatedAdjustments: const [],
          updatedCustomer: customer,
          wasDuplicate: true,
        );
      }
    }

    final ts = now ?? DateTime.now();
    var remainingToAllocate = amountPaise;
    final allocations = <PaymentAllocation>[];
    final updatedInvoices = <MonthlyInvoice>[];
    final updatedAdjustments = <LedgerAdjustment>[];

    // Candidate open invoices for this customer
    final openInvoices = existingInvoices
        .where((inv) =>
            inv.customerId == customer.id &&
            inv.status != InvoiceStatus.draft &&
            inv.remainingPaise > 0)
        .toList()
      ..sort((a, b) => a.periodKey.compareTo(b.periodKey));

    // Order target invoice first if specified
    final orderedInvoices = <MonthlyInvoice>[];
    if (targetInvoiceId != null) {
      for (final inv in openInvoices) {
        if (inv.id == targetInvoiceId) orderedInvoices.add(inv);
      }
    }
    for (final inv in openInvoices) {
      if (inv.id != targetInvoiceId) orderedInvoices.add(inv);
    }

    // Open debit adjustments (like opening balance), oldest first
    final openDebits = existingAdjustments
        .where((a) =>
            !a.reversed &&
            a.customerId == customer.id &&
            a.amountPaise > 0 &&
            a.remainingPaise > 0)
        .toList()
      ..sort((a, b) => a.effectiveDate.compareTo(b.effectiveDate));

    // If no target invoice specified, settle open debit adjustments older than invoices first, then invoices oldest-first.
    if (targetInvoiceId == null) {
      for (final adj in openDebits) {
        if (remainingToAllocate <= 0) break;
        final apply = remainingToAllocate < adj.remainingPaise
            ? remainingToAllocate
            : adj.remainingPaise;
        if (apply > 0) {
          remainingToAllocate -= apply;
          updatedAdjustments
              .add(adj.copyWith(remainingPaise: adj.remainingPaise - apply));
          allocations.add(PaymentAllocation(
            id: '${paymentId}_adj_${allocations.length + 1}',
            farmId: farmId,
            paymentId: paymentId,
            customerId: customer.id,
            adjustmentId: adj.id,
            amountPaise: apply,
            createdAt: ts,
          ));
        }
      }
    }

    for (final inv in orderedInvoices) {
      if (remainingToAllocate <= 0) break;
      final apply = remainingToAllocate < inv.remainingPaise
          ? remainingToAllocate
          : inv.remainingPaise;
      if (apply > 0) {
        remainingToAllocate -= apply;
        final newPaid = inv.paidPaise + apply;
        final newStatus = inv.copyWith(paidPaise: newPaid).effectiveStatus(ts);
        updatedInvoices.add(inv.copyWith(paidPaise: newPaid, status: newStatus));
        allocations.add(PaymentAllocation(
          id: '${paymentId}_inv_${allocations.length + 1}',
          farmId: farmId,
          paymentId: paymentId,
          customerId: customer.id,
          invoiceId: inv.id,
          amountPaise: apply,
          createdAt: ts,
        ));
      }
    }

    if (targetInvoiceId != null) {
      for (final adj in openDebits) {
        if (remainingToAllocate <= 0) break;
        final apply = remainingToAllocate < adj.remainingPaise
            ? remainingToAllocate
            : adj.remainingPaise;
        if (apply > 0) {
          remainingToAllocate -= apply;
          updatedAdjustments
              .add(adj.copyWith(remainingPaise: adj.remainingPaise - apply));
          allocations.add(PaymentAllocation(
            id: '${paymentId}_adj_${allocations.length + 1}',
            farmId: farmId,
            paymentId: paymentId,
            customerId: customer.id,
            adjustmentId: adj.id,
            amountPaise: apply,
            createdAt: ts,
          ));
        }
      }
    }

    LedgerAdjustment? creditEntry;
    var updatedCustomer = customer;
    if (remainingToAllocate > 0) {
      updatedCustomer = customer.copyWith(
        creditBalancePaise: customer.creditBalancePaise + remainingToAllocate,
        updatedAt: ts,
      );
      creditEntry = LedgerAdjustment(
        id: '${paymentId}_credit',
        farmId: farmId,
        customerId: customer.id,
        amountPaise: -remainingToAllocate,
        remainingPaise: 0,
        effectiveDate: paymentDate,
        periodKey: DairyMath.periodKey(paymentDate.year, paymentDate.month),
        reason: 'Advance payment credit (Ref: ${reference.isEmpty ? paymentId : reference})',
        kind: 'advance_credit',
        createdByUid: recordedByUid,
        createdAt: ts,
        sourcePaymentId: paymentId,
      );
    }

    final payment = Payment(
      id: paymentId,
      farmId: farmId,
      customerId: customer.id,
      amountPaise: amountPaise,
      paymentDate: paymentDate,
      method: method,
      reference: reference,
      notes: notes,
      targetInvoiceId: targetInvoiceId,
      idempotencyKey: idempotencyKey,
      unallocatedCreditPaise: remainingToAllocate,
      recordedByUid: recordedByUid,
      createdAt: ts,
    );

    return PaymentResult(
      payment: payment,
      allocations: allocations,
      updatedInvoices: updatedInvoices,
      updatedAdjustments: updatedAdjustments,
      updatedCustomer: updatedCustomer,
      creditAdjustment: creditEntry,
      wasDuplicate: false,
    );
  }
}
