/**
 * Same arithmetic as the app (lib/core/utils/money.dart, lib/domain/billing):
 * money in integer paise, milk in integer millilitres, half-up rounding.
 */
function lineCharge(ml, ratePaise) {
  if (!(ml > 0) || !(ratePaise > 0)) return 0;
  return Math.floor((ml * ratePaise + 500) / 1000);
}

/** days: milkDays documents; startDates: customerId -> 'yyyy-MM-dd'. */
function milkTotals(days, startDates) {
  const totals = {};
  for (const day of days) {
    const entries = day.entries || {};
    for (const [cid, e] of Object.entries(entries)) {
      const start = startDates[cid];
      if (start && day.date < start) continue; // never bill before start date
      const ml = Number(e.ml) || 0;
      if (ml <= 0) continue;
      const amount = lineCharge(ml, Number(e.rate) || 0);
      const t = totals[cid] || { ml: 0, amount: 0 };
      t.ml += ml;
      t.amount += amount;
      totals[cid] = t;
    }
  }
  return totals;
}

function paidTotals(payments) {
  const totals = {};
  for (const p of payments) {
    totals[p.customerId] = (totals[p.customerId] || 0) + (Number(p.amountPaise) || 0);
  }
  return totals;
}

module.exports = { lineCharge, milkTotals, paidTotals };
