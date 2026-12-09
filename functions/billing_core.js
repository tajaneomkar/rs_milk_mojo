/**
 * Pure deterministic integer-paise & integer-millilitre billing engine
 * shared by Dairy Ledger Cloud Functions and verified by Node tests.
 */

function lineChargePaise(millilitres, ratePerLitrePaise) {
  if (!Number.isInteger(millilitres) || !Number.isInteger(ratePerLitrePaise)) {
    throw new Error('Quantities and rates must be integers (mL and paise).');
  }
  if (millilitres < 0 || ratePerLitrePaise < 0) {
    throw new Error('Quantities and rates must be non-negative.');
  }
  if (millilitres === 0 || ratePerLitrePaise === 0) return 0;
  return Math.floor((millilitres * ratePerLitrePaise + 500) / 1000);
}

function periodKey(year, month) {
  return `${String(year).padStart(4, '0')}-${String(month).padStart(2, '0')}`;
}

function computeDueDateIso(year, month, dueDay) {
  const nextMonth = month === 12 ? 1 : month + 1;
  const nextYear = month === 12 ? year + 1 : year;
  const daysInNext = new Date(nextYear, nextMonth, 0).getDate();
  const clamped = Math.max(1, Math.min(dueDay || 5, daysInNext));
  return new Date(Date.UTC(nextYear, nextMonth - 1, clamped, 18, 0, 0)).toISOString();
}

function computeInvoiceRemainingPaise(inv) {
  const net = (inv.newMilkChargesPaise || 0) + (inv.adjustmentsPaise || 0);
  return Math.max(0, net - (inv.paidPaise || 0));
}

function computeEffectiveStatus(inv, nowIso) {
  if (inv.status === 'draft') return 'draft';
  const rem = computeInvoiceRemainingPaise(inv);
  if (rem <= 0) return 'paid';
  const nowDay = nowIso.slice(0, 10);
  const dueDay = String(inv.dueDate || '').slice(0, 10);
  if (dueDay && nowDay > dueDay) return 'overdue';
  if ((inv.paidPaise || 0) > 0) return 'partially_paid';
  return 'unpaid';
}

function buildFinalizedInvoicePayload({
  farmId,
  customer,
  year,
  month,
  preferredDueDay,
  invoiceNumber,
  deliveries,
  earlierInvoices,
  adjustments,
  actorUid,
  nowIso,
}) {
  const pKey = periodKey(year, month);
  const billable = deliveries
    .filter(
      (d) =>
        d.customerId === customer.id &&
        String(d.dateKey).startsWith(pKey) &&
        d.status === 'delivered'
    )
    .sort((a, b) => {
      if (a.dateKey !== b.dateKey) return a.dateKey.localeCompare(b.dateKey);
      return a.shift === 'morning' ? -1 : 1;
    });

  let totalLitresMl = 0;
  let newMilkChargesPaise = 0;
  const lineItems = billable.map((d) => {
    const amountPaise = lineChargePaise(d.quantityMl, d.ratePerLitrePaise);
    totalLitresMl += d.quantityMl;
    newMilkChargesPaise += amountPaise;
    return {
      dateKey: d.dateKey,
      shift: d.shift,
      quantityMl: d.quantityMl,
      ratePerLitrePaise: d.ratePerLitrePaise,
      amountPaise,
      deliveryId: d.id,
    };
  });

  const periodAdjustments = adjustments.filter(
    (a) =>
      !a.reversed &&
      a.customerId === customer.id &&
      a.periodKey === pKey &&
      a.kind !== 'advance_credit'
  );
  const adjustmentsPaise = periodAdjustments.reduce(
    (sum, a) => sum + (a.amountPaise || 0),
    0
  );

  const prevBills = earlierInvoices
    .filter(
      (inv) =>
        inv.customerId === customer.id &&
        inv.status !== 'draft' &&
        inv.periodKey < pKey &&
        computeInvoiceRemainingPaise(inv) > 0
    )
    .sort((a, b) => a.periodKey.localeCompare(b.periodKey))
    .map((inv) => ({
      invoiceId: inv.id,
      invoiceNumber: inv.invoiceNumber,
      periodKey: inv.periodKey,
      outstandingPaise: computeInvoiceRemainingPaise(inv),
    }));

  const prevOpenAdj = adjustments
    .filter(
      (a) =>
        !a.reversed &&
        a.customerId === customer.id &&
        a.periodKey < pKey &&
        a.amountPaise > 0 &&
        (a.remainingPaise || 0) > 0
    )
    .reduce((sum, a) => sum + a.remainingPaise, 0);

  const previousBalanceSnapshotPaise =
    prevBills.reduce((sum, b) => sum + b.outstandingPaise, 0) + prevOpenAdj;

  const netCurrent = newMilkChargesPaise + adjustmentsPaise;
  let creditApplied = 0;
  let nextCredit = customer.creditBalancePaise || 0;
  if (nextCredit > 0 && netCurrent > 0) {
    creditApplied = Math.min(nextCredit, netCurrent);
    nextCredit -= creditApplied;
  }

  const dueDate = computeDueDateIso(
    year,
    month,
    customer.billingDueDay || preferredDueDay || 5
  );

  const invoice = {
    id: `${customer.id}_${pKey}`,
    farmId,
    customerId: customer.id,
    customerNameSnapshot: customer.name,
    periodKey: pKey,
    invoiceNumber,
    issueDate: nowIso,
    dueDate,
    totalLitresMl,
    newMilkChargesPaise,
    adjustmentsPaise,
    previousBalanceSnapshotPaise,
    snapshotTotalDuePaise: previousBalanceSnapshotPaise + netCurrent,
    paidPaise: creditApplied,
    status: 'unpaid',
    lineItems,
    previousBillsSnapshot: prevBills,
    revision: 1,
    correctionHistory: [],
    finalizedByUid: actorUid,
    finalizedAt: nowIso,
  };
  invoice.status = computeEffectiveStatus(invoice, nowIso);
  invoice.originalSnapshotJson = { ...invoice };

  return {
    invoice,
    updatedCustomerCreditPaise: nextCredit,
    billedDeliveryIds: billable.map((d) => d.id),
  };
}

function allocatePaymentPayload({
  paymentId,
  farmId,
  customer,
  amountPaise,
  paymentDateIso,
  method,
  reference,
  notes,
  targetInvoiceId,
  idempotencyKey,
  actorUid,
  invoices,
  adjustments,
  nowIso,
}) {
  if (!Number.isInteger(amountPaise) || amountPaise <= 0) {
    throw new Error('Payment amount must be a positive integer (paise).');
  }

  let remainingToAllocate = amountPaise;
  const allocations = [];
  const updatedInvoices = [];
  const updatedAdjustments = [];

  const openInvoices = invoices
    .filter(
      (inv) =>
        inv.customerId === customer.id &&
        inv.status !== 'draft' &&
        computeInvoiceRemainingPaise(inv) > 0
    )
    .sort((a, b) => a.periodKey.localeCompare(b.periodKey));

  const orderedInvoices = [];
  if (targetInvoiceId) {
    for (const inv of openInvoices) {
      if (inv.id === targetInvoiceId) orderedInvoices.push(inv);
    }
  }
  for (const inv of openInvoices) {
    if (inv.id !== targetInvoiceId) orderedInvoices.push(inv);
  }

  const openDebits = adjustments
    .filter(
      (a) =>
        !a.reversed &&
        a.customerId === customer.id &&
        a.amountPaise > 0 &&
        (a.remainingPaise || 0) > 0
    )
    .sort((a, b) => String(a.effectiveDate).localeCompare(String(b.effectiveDate)));

  if (!targetInvoiceId) {
    for (const adj of openDebits) {
      if (remainingToAllocate <= 0) break;
      const apply = Math.min(remainingToAllocate, adj.remainingPaise);
      if (apply > 0) {
        remainingToAllocate -= apply;
        updatedAdjustments.push({
          ...adj,
          remainingPaise: adj.remainingPaise - apply,
        });
        allocations.push({
          id: `${paymentId}_adj_${allocations.length + 1}`,
          farmId,
          paymentId,
          customerId: customer.id,
          adjustmentId: adj.id,
          amountPaise: apply,
          reversed: false,
          createdAt: nowIso,
        });
      }
    }
  }

  for (const inv of orderedInvoices) {
    if (remainingToAllocate <= 0) break;
    const rem = computeInvoiceRemainingPaise(inv);
    const apply = Math.min(remainingToAllocate, rem);
    if (apply > 0) {
      remainingToAllocate -= apply;
      const updated = {
        ...inv,
        paidPaise: (inv.paidPaise || 0) + apply,
      };
      updated.status = computeEffectiveStatus(updated, nowIso);
      updatedInvoices.push(updated);
      allocations.push({
        id: `${paymentId}_inv_${allocations.length + 1}`,
        farmId,
        paymentId,
        customerId: customer.id,
        invoiceId: inv.id,
        amountPaise: apply,
        reversed: false,
        createdAt: nowIso,
      });
    }
  }

  if (targetInvoiceId) {
    for (const adj of openDebits) {
      if (remainingToAllocate <= 0) break;
      const apply = Math.min(remainingToAllocate, adj.remainingPaise);
      if (apply > 0) {
        remainingToAllocate -= apply;
        updatedAdjustments.push({
          ...adj,
          remainingPaise: adj.remainingPaise - apply,
        });
        allocations.push({
          id: `${paymentId}_adj_${allocations.length + 1}`,
          farmId,
          paymentId,
          customerId: customer.id,
          adjustmentId: adj.id,
          amountPaise: apply,
          reversed: false,
          createdAt: nowIso,
        });
      }
    }
  }

  let creditEntry = null;
  let updatedCredit = customer.creditBalancePaise || 0;
  if (remainingToAllocate > 0) {
    updatedCredit += remainingToAllocate;
    const dt = new Date(paymentDateIso);
    creditEntry = {
      id: `${paymentId}_credit`,
      farmId,
      customerId: customer.id,
      amountPaise: -remainingToAllocate,
      remainingPaise: 0,
      effectiveDate: paymentDateIso,
      periodKey: periodKey(dt.getUTCFullYear(), dt.getUTCMonth() + 1),
      reason: `Advance payment credit (Ref: ${reference || paymentId})`,
      kind: 'advance_credit',
      createdByUid: actorUid,
      createdAt: nowIso,
      sourcePaymentId: paymentId,
      reversed: false,
    };
  }

  const payment = {
    id: paymentId,
    farmId,
    customerId: customer.id,
    amountPaise,
    paymentDate: paymentDateIso,
    method: method || 'cash',
    reference: reference || '',
    notes: notes || '',
    targetInvoiceId: targetInvoiceId || null,
    idempotencyKey,
    unallocatedCreditPaise: remainingToAllocate,
    reversed: false,
    recordedByUid: actorUid,
    createdAt: nowIso,
  };

  return {
    payment,
    allocations,
    updatedInvoices,
    updatedAdjustments,
    updatedCustomer: { ...customer, creditBalancePaise: updatedCredit },
    creditEntry,
  };
}

module.exports = {
  lineChargePaise,
  periodKey,
  computeDueDateIso,
  computeInvoiceRemainingPaise,
  computeEffectiveStatus,
  buildFinalizedInvoicePayload,
  allocatePaymentPayload,
};
