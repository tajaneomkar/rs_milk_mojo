/**
 * RS Milk Mojo – optional Cloud Functions (needs the Firebase Blaze plan).
 *
 * The app already keeps month totals correct on its own. These triggers are a
 * server-side safety net: whenever milk entries or payments change, the
 * month's totals (farms/{uid}/months/{yyyy-MM}) are recalculated from the
 * real records. This repairs totals if two phones edited the same month at
 * once, and ignores any milk entry dated before a customer's start date.
 *
 * The app works without deploying these functions.
 */
const { onDocumentWritten } = require('firebase-functions/v2/firestore');
const { setGlobalOptions } = require('firebase-functions/v2');
const admin = require('firebase-admin');
const { milkTotals, paidTotals } = require('./totals');

admin.initializeApp();
const db = admin.firestore();

setGlobalOptions({ region: 'asia-south1', maxInstances: 5 });

async function recalcMilk(farmId, month) {
  const farm = db.collection('farms').doc(farmId);
  const [days, customers] = await Promise.all([
    farm.collection('milkDays').where('month', '==', month).get(),
    farm.collection('customers').get(),
  ]);
  const startDates = {};
  customers.forEach((c) => {
    startDates[c.id] = c.get('startDate');
  });
  const milk = milkTotals(days.docs.map((d) => d.data()), startDates);
  await farm
    .collection('months')
    .doc(month)
    .set({ month, milk }, { mergeFields: ['month', 'milk'] });
}

async function recalcPaid(farmId, month) {
  const farm = db.collection('farms').doc(farmId);
  const payments = await farm.collection('payments').where('billMonth', '==', month).get();
  const paid = paidTotals(payments.docs.map((d) => d.data()));
  await farm
    .collection('months')
    .doc(month)
    .set({ month, paid }, { mergeFields: ['month', 'paid'] });
}

exports.recalcMilkTotals = onDocumentWritten('farms/{farmId}/milkDays/{dayId}', async (event) => {
  const after = event.data.after.exists ? event.data.after.data() : null;
  const before = event.data.before.exists ? event.data.before.data() : null;
  const months = new Set([after && after.month, before && before.month].filter(Boolean));
  for (const month of months) {
    await recalcMilk(event.params.farmId, month);
  }
});

exports.recalcPaidTotals = onDocumentWritten('farms/{farmId}/payments/{paymentId}', async (event) => {
  const after = event.data.after.exists ? event.data.after.data() : null;
  const before = event.data.before.exists ? event.data.before.data() : null;
  const months = new Set([after && after.billMonth, before && before.billMonth].filter(Boolean));
  for (const month of months) {
    await recalcPaid(event.params.farmId, month);
  }
});
