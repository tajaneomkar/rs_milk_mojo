const test = require('node:test');
const assert = require('node:assert/strict');
const {
  lineChargePaise,
  buildFinalizedInvoicePayload,
  allocatePaymentPayload,
  computeInvoiceRemainingPaise,
} = require('./billing_core');

test('integer paise rounding half-up', () => {
  assert.equal(lineChargePaise(1000, 6500), 6500);
  assert.equal(lineChargePaise(500, 6501), 3251);
  assert.equal(lineChargePaise(250, 6501), 1625);
});

test('Jan-Feb-Mar carry-forward acceptance scenario in Node billing core', () => {
  const customer = { id: 'c1', name: 'Patil', creditBalancePaise: 0 };
  const janBuilt = buildFinalizedInvoicePayload({
    farmId: 'f1',
    customer,
    year: 2026,
    month: 1,
    preferredDueDay: 5,
    invoiceNumber: 'DL-202601-001',
    deliveries: [
      { id: 'd1', customerId: 'c1', dateKey: '2026-01-01', shift: 'morning', quantityMl: 30000, ratePerLitrePaise: 5000, status: 'delivered' },
    ],
    earlierInvoices: [],
    adjustments: [],
    actorUid: 'owner1',
    nowIso: '2026-01-31T20:00:00.000Z',
  });
  assert.equal(janBuilt.invoice.newMilkChargesPaise, 150000);

  const pay500 = allocatePaymentPayload({
    paymentId: 'p1',
    farmId: 'f1',
    customer,
    amountPaise: 50000,
    paymentDateIso: '2026-02-02T10:00:00.000Z',
    method: 'cash',
    idempotencyKey: 'k1',
    actorUid: 'owner1',
    invoices: [janBuilt.invoice],
    adjustments: [],
    nowIso: '2026-02-02T10:00:00.000Z',
  });
  const janAfter500 = pay500.updatedInvoices[0];
  assert.equal(computeInvoiceRemainingPaise(janAfter500), 100000);

  const febBuilt = buildFinalizedInvoicePayload({
    farmId: 'f1',
    customer,
    year: 2026,
    month: 2,
    preferredDueDay: 5,
    invoiceNumber: 'DL-202602-001',
    deliveries: [
      { id: 'd2', customerId: 'c1', dateKey: '2026-02-01', shift: 'morning', quantityMl: 36000, ratePerLitrePaise: 5000, status: 'delivered' },
    ],
    earlierInvoices: [janAfter500],
    adjustments: [],
    actorUid: 'owner1',
    nowIso: '2026-02-28T20:00:00.000Z',
  });
  assert.equal(febBuilt.invoice.previousBalanceSnapshotPaise, 100000);
  assert.equal(febBuilt.invoice.snapshotTotalDuePaise, 280000);

  const pay1000 = allocatePaymentPayload({
    paymentId: 'p2',
    farmId: 'f1',
    customer,
    amountPaise: 100000,
    paymentDateIso: '2026-03-01T10:00:00.000Z',
    method: 'upi',
    targetInvoiceId: janAfter500.id,
    idempotencyKey: 'k2',
    actorUid: 'owner1',
    invoices: [janAfter500, febBuilt.invoice],
    adjustments: [],
    nowIso: '2026-03-01T10:00:00.000Z',
  });
  const janPaid = pay1000.updatedInvoices[0];
  assert.equal(janPaid.status, 'paid');
  assert.equal(computeInvoiceRemainingPaise(janPaid), 0);
  assert.equal(computeInvoiceRemainingPaise(febBuilt.invoice), 180000);
});
