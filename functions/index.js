const { onCall, HttpsError } = require('firebase-functions/v2/https');
const admin = require('firebase-admin');
const {
  buildFinalizedInvoicePayload,
  allocatePaymentPayload,
  computeEffectiveStatus,
  periodKey,
} = require('./billing_core');

admin.initializeApp();
const db = admin.firestore();

async function requireOwner(farmId, uid) {
  if (!uid) {
    throw new HttpsError('unauthenticated', 'Authentication required.');
  }
  const memberSnap = await db
    .collection('farms')
    .doc(farmId)
    .collection('members')
    .doc(uid)
    .get();
  if (!memberSnap.exists || !memberSnap.data().active || memberSnap.data().role !== 'owner') {
    throw new HttpsError('permission-denied', 'Only the farm owner can perform this action.');
  }
  return memberSnap.data();
}

exports.inviteFarmStaff = onCall(async (request) => {
  const { farmId, email, role } = request.data || {};
  const uid = request.auth?.uid;
  await requireOwner(farmId, uid);

  const cleanEmail = String(email || '').trim().toLowerCase();
  if (!cleanEmail.includes('@')) {
    throw new HttpsError('invalid-argument', 'Valid email is required.');
  }
  const inviteRef = db.collection('farms').doc(farmId).collection('invites').doc();
  const invite = {
    id: inviteRef.id,
    farmId,
    email: cleanEmail,
    role: role === 'owner' ? 'owner' : 'staff',
    invitedByUid: uid,
    status: 'pending',
    createdAt: new Date().toISOString(),
  };
  await inviteRef.set(invite);
  return invite;
});

exports.finalizeMonthlyInvoice = onCall(async (request) => {
  const { farmId, customerId, year, month } = request.data || {};
  const uid = request.auth?.uid;
  await requireOwner(farmId, uid);

  const farmRef = db.collection('farms').doc(farmId);
  const pKey = periodKey(year, month);
  const invoiceId = `${customerId}_${pKey}`;

  return db.runTransaction(async (tx) => {
    const existingSnap = await tx.get(farmRef.collection('invoices').doc(invoiceId));
    if (existingSnap.exists && existingSnap.data().status !== 'draft') {
      return existingSnap.data();
    }

    const [farmSnap, custSnap, delivSnap, invSnap, adjSnap] = await Promise.all([
      tx.get(farmRef),
      tx.get(farmRef.collection('customers').doc(customerId)),
      tx.get(farmRef.collection('deliveries').where('customerId', '==', customerId)),
      tx.get(farmRef.collection('invoices').where('customerId', '==', customerId)),
      tx.get(farmRef.collection('adjustments').where('customerId', '==', customerId)),
    ]);

    if (!farmSnap.exists || !custSnap.exists) {
      throw new HttpsError('not-found', 'Farm or customer not found.');
    }

    const nowIso = new Date().toISOString();
    const seq = String(
      invSnap.docs.filter((d) => d.data().periodKey === pKey).length + 1
    ).padStart(3, '0');
    const invoiceNumber = `DL-${String(year).padStart(4, '0')}${String(month).padStart(2, '0')}-${seq}`;

    const built = buildFinalizedInvoicePayload({
      farmId,
      customer: custSnap.data(),
      year,
      month,
      preferredDueDay: farmSnap.data().preferredDueDay,
      invoiceNumber,
      deliveries: delivSnap.docs.map((d) => d.data()),
      earlierInvoices: invSnap.docs.map((d) => d.data()),
      adjustments: adjSnap.docs.map((d) => d.data()),
      actorUid: uid,
      nowIso,
    });

    tx.set(farmRef.collection('invoices').doc(invoiceId), built.invoice);
    tx.update(farmRef.collection('customers').doc(customerId), {
      creditBalancePaise: built.updatedCustomerCreditPaise,
      updatedAt: nowIso,
    });
    for (const delivId of built.billedDeliveryIds) {
      tx.update(farmRef.collection('deliveries').doc(delivId), {
        billedInvoiceId: invoiceId,
      });
    }
    const auditRef = farmRef.collection('audit_events').doc();
    tx.set(auditRef, {
      id: auditRef.id,
      farmId,
      action: 'invoice_finalized',
      entityType: 'invoice',
      entityId: invoiceId,
      actorUid: uid,
      summary: `Finalized ${invoiceNumber} for ${custSnap.data().name}`,
      createdAt: nowIso,
    });
    return built.invoice;
  });
});

exports.bulkFinalizeMonthlyInvoices = onCall(async (request) => {
  const { farmId, year, month } = request.data || {};
  const uid = request.auth?.uid;
  await requireOwner(farmId, uid);

  const customersSnap = await db
    .collection('farms')
    .doc(farmId)
    .collection('customers')
    .where('archived', '==', false)
    .get();

  const invoices = [];
  for (const cDoc of customersSnap.docs) {
    const res = await exports.finalizeMonthlyInvoice.run({
      auth: request.auth,
      data: { farmId, customerId: cDoc.id, year, month },
    });
    invoices.push(res);
  }
  return { invoices };
});

exports.correctMonthlyInvoice = onCall(async (request) => {
  const { farmId, invoiceId, reason } = request.data || {};
  const uid = request.auth?.uid;
  await requireOwner(farmId, uid);
  if (!String(reason || '').trim()) {
    throw new HttpsError('invalid-argument', 'Correction reason is required.');
  }

  const farmRef = db.collection('farms').doc(farmId);
  return db.runTransaction(async (tx) => {
    const invRef = farmRef.collection('invoices').doc(invoiceId);
    const invSnap = await tx.get(invRef);
    if (!invSnap.exists) throw new HttpsError('not-found', 'Invoice not found.');
    const existing = invSnap.data();
    const [yearStr, monthStr] = existing.periodKey.split('-');
    const year = Number(yearStr);
    const month = Number(monthStr);

    const [farmSnap, custSnap, delivSnap, allInvSnap, adjSnap] = await Promise.all([
      tx.get(farmRef),
      tx.get(farmRef.collection('customers').doc(existing.customerId)),
      tx.get(farmRef.collection('deliveries').where('customerId', '==', existing.customerId)),
      tx.get(farmRef.collection('invoices').where('customerId', '==', existing.customerId)),
      tx.get(farmRef.collection('adjustments').where('customerId', '==', existing.customerId)),
    ]);

    const nowIso = new Date().toISOString();
    const rebuilt = buildFinalizedInvoicePayload({
      farmId,
      customer: custSnap.data(),
      year,
      month,
      preferredDueDay: farmSnap.data().preferredDueDay,
      invoiceNumber: existing.invoiceNumber,
      deliveries: delivSnap.docs.map((d) => d.data()),
      earlierInvoices: allInvSnap.docs
        .map((d) => d.data())
        .filter((i) => i.id !== invoiceId),
      adjustments: adjSnap.docs.map((d) => d.data()),
      actorUid: uid,
      nowIso: existing.issueDate,
    });

    const correction = {
      reason: String(reason).trim(),
      correctedByUid: uid,
      correctedAt: nowIso,
      previousNewChargesPaise: existing.newMilkChargesPaise,
      updatedNewChargesPaise: rebuilt.invoice.newMilkChargesPaise,
      previousTotalMl: existing.totalLitresMl,
      updatedTotalMl: rebuilt.invoice.totalLitresMl,
    };

    const updated = {
      ...existing,
      totalLitresMl: rebuilt.invoice.totalLitresMl,
      newMilkChargesPaise: rebuilt.invoice.newMilkChargesPaise,
      adjustmentsPaise: rebuilt.invoice.adjustmentsPaise,
      lineItems: rebuilt.invoice.lineItems,
      revision: (existing.revision || 1) + 1,
      originalSnapshotJson: existing.originalSnapshotJson || existing,
      correctionHistory: [...(existing.correctionHistory || []), correction],
    };
    updated.status = computeEffectiveStatus(updated, nowIso);
    tx.set(invRef, updated);

    const auditRef = farmRef.collection('audit_events').doc();
    tx.set(auditRef, {
      id: auditRef.id,
      farmId,
      action: 'invoice_corrected',
      entityType: 'invoice',
      entityId: invoiceId,
      actorUid: uid,
      summary: `Corrected ${existing.invoiceNumber}: ${correction.reason}`,
      createdAt: nowIso,
    });
    return updated;
  });
});

exports.recordCustomerPayment = onCall(async (request) => {
  const {
    farmId,
    customerId,
    amountPaise,
    paymentDate,
    method,
    reference,
    notes,
    targetInvoiceId,
    idempotencyKey,
  } = request.data || {};
  const uid = request.auth?.uid;
  await requireOwner(farmId, uid);

  const farmRef = db.collection('farms').doc(farmId);
  return db.runTransaction(async (tx) => {
    const existingPaySnap = await tx.get(
      farmRef
        .collection('payments')
        .where('idempotencyKey', '==', idempotencyKey)
        .limit(1)
    );
    const custSnap = await tx.get(farmRef.collection('customers').doc(customerId));
    if (!custSnap.exists) throw new HttpsError('not-found', 'Customer not found.');

    if (!existingPaySnap.empty) {
      return {
        payment: existingPaySnap.docs[0].data(),
        customer: custSnap.data(),
        wasDuplicate: true,
      };
    }

    const [invSnap, adjSnap] = await Promise.all([
      tx.get(farmRef.collection('invoices').where('customerId', '==', customerId)),
      tx.get(farmRef.collection('adjustments').where('customerId', '==', customerId)),
    ]);

    const payRef = farmRef.collection('payments').doc();
    const nowIso = new Date().toISOString();
    const result = allocatePaymentPayload({
      paymentId: payRef.id,
      farmId,
      customer: custSnap.data(),
      amountPaise,
      paymentDateIso: paymentDate || nowIso,
      method,
      reference,
      notes,
      targetInvoiceId,
      idempotencyKey,
      actorUid: uid,
      invoices: invSnap.docs.map((d) => d.data()),
      adjustments: adjSnap.docs.map((d) => d.data()),
      nowIso,
    });

    tx.set(payRef, result.payment);
    for (const alloc of result.allocations) {
      tx.set(farmRef.collection('payment_allocations').doc(alloc.id), alloc);
    }
    for (const inv of result.updatedInvoices) {
      tx.set(farmRef.collection('invoices').doc(inv.id), inv);
    }
    for (const adj of result.updatedAdjustments) {
      tx.set(farmRef.collection('adjustments').doc(adj.id), adj);
    }
    if (result.creditEntry) {
      tx.set(
        farmRef.collection('adjustments').doc(result.creditEntry.id),
        result.creditEntry
      );
    }
    tx.set(farmRef.collection('customers').doc(customerId), result.updatedCustomer);

    const auditRef = farmRef.collection('audit_events').doc();
    tx.set(auditRef, {
      id: auditRef.id,
      farmId,
      action: 'payment_recorded',
      entityType: 'payment',
      entityId: payRef.id,
      actorUid: uid,
      summary: `Recorded payment of ${amountPaise} paise for ${custSnap.data().name}`,
      createdAt: nowIso,
    });

    return {
      payment: result.payment,
      customer: result.updatedCustomer,
      wasDuplicate: false,
    };
  });
});

exports.reverseCustomerPayment = onCall(async (request) => {
  const { farmId, paymentId, reason } = request.data || {};
  const uid = request.auth?.uid;
  await requireOwner(farmId, uid);
  if (!String(reason || '').trim()) {
    throw new HttpsError('invalid-argument', 'Reversal reason is required.');
  }

  const farmRef = db.collection('farms').doc(farmId);
  return db.runTransaction(async (tx) => {
    const payRef = farmRef.collection('payments').doc(paymentId);
    const paySnap = await tx.get(payRef);
    if (!paySnap.exists) throw new HttpsError('not-found', 'Payment not found.');
    const payment = paySnap.data();
    if (payment.reversed) {
      throw new HttpsError('failed-precondition', 'Payment already reversed.');
    }

    const allocSnap = await tx.get(
      farmRef.collection('payment_allocations').where('paymentId', '==', paymentId)
    );
    const nowIso = new Date().toISOString();

    tx.update(payRef, {
      reversed: true,
      reversalReason: String(reason).trim(),
      reversedByUid: uid,
      reversedAt: nowIso,
    });

    for (const aDoc of allocSnap.docs) {
      const a = aDoc.data();
      tx.update(aDoc.ref, { reversed: true });
      if (a.invoiceId) {
        const invRef = farmRef.collection('invoices').doc(a.invoiceId);
        const invSnap = await tx.get(invRef);
        if (invSnap.exists) {
          const inv = invSnap.data();
          const newPaid = Math.max(0, (inv.paidPaise || 0) - a.amountPaise);
          const updated = { ...inv, paidPaise: newPaid };
          updated.status = computeEffectiveStatus(updated, nowIso);
          tx.set(invRef, updated);
        }
      }
      if (a.adjustmentId) {
        const adjRef = farmRef.collection('adjustments').doc(a.adjustmentId);
        const adjSnap = await tx.get(adjRef);
        if (adjSnap.exists) {
          const adj = adjSnap.data();
          tx.update(adjRef, {
            remainingPaise: (adj.remainingPaise || 0) + a.amountPaise,
          });
        }
      }
    }

    if ((payment.unallocatedCreditPaise || 0) > 0) {
      const custRef = farmRef.collection('customers').doc(payment.customerId);
      const custSnap = await tx.get(custRef);
      if (custSnap.exists) {
        const curCred = custSnap.data().creditBalancePaise || 0;
        tx.update(custRef, {
          creditBalancePaise: Math.max(0, curCred - payment.unallocatedCreditPaise),
        });
      }
    }

    const auditRef = farmRef.collection('audit_events').doc();
    tx.set(auditRef, {
      id: auditRef.id,
      farmId,
      action: 'payment_reversed',
      entityType: 'payment',
      entityId: paymentId,
      actorUid: uid,
      summary: `Reversed payment ${paymentId}: ${String(reason).trim()}`,
      createdAt: nowIso,
    });

    return { ok: true };
  });
});
