import '../../../core/l10n/l10n.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/billing/billing.dart';
import '../../../domain/models/farm.dart';

/// "1.5 L" / "1.5 लि." in the current language.
String qtyText(L10n l, int ml) =>
    '${Money.litres(ml, unit: false)} ${l.t('litre_short')}';

/// Dates that have more than one delivery (morning and evening).
Set<String> twoShiftDates(List<BillLine> lines) {
  final seen = <String>{};
  final twice = <String>{};
  for (final line in lines) {
    if (!seen.add(line.dateKey)) twice.add(line.dateKey);
  }
  return twice;
}

/// Plain-text monthly bill for WhatsApp / copying, in the language of [l].
String buildBillText({
  required L10n l,
  required Farm farm,
  required CustomerBill bill,
  required List<BillLine> lines,
}) {
  final twice = twoShiftDates(lines);
  const sep = '-------------------------';
  final b = StringBuffer()
    ..writeln('*${l.t('wa_title')}*')
    ..writeln();
  if (farm.dairyName.trim().isNotEmpty) {
    b.writeln('${l.t('wa_dairy')}: ${farm.dairyName.trim()}');
  }
  if (farm.farmerName.trim().isNotEmpty) {
    final phone = farm.phone.trim().isEmpty ? '' : ' (${farm.phone.trim()})';
    b.writeln('${l.t('wa_farmer')}: ${farm.farmerName.trim()}$phone');
  }
  b
    ..writeln('${l.t('wa_customer')}: ${bill.customer.name.trim()}')
    ..writeln('${l.t('wa_month')}: ${l.monthYear(bill.month)}')
    ..writeln();

  if (lines.isEmpty) {
    b.writeln(l.t('wa_no_milk'));
  } else {
    for (final line in lines) {
      final day = l.dayMonth(Dates.parse(line.dateKey));
      final shift = twice.contains(line.dateKey)
          ? ' (${l.t(line.shift.l10nKey)})'
          : '';
      b.writeln(
        '$day$shift – ${qtyText(l, line.ml)} – ${Money.format(line.amountPaise)}',
      );
    }
  }

  b
    ..writeln(sep)
    ..writeln('${l.t('bill_total_milk')}: ${qtyText(l, bill.milkMl)}')
    ..writeln('${l.t('bill_milk_amount')}: ${Money.format(bill.milkPaise)}');
  if (bill.previousPaise < 0) {
    b.writeln(
      '${l.t('bill_previous_advance')}: ${Money.format(-bill.previousPaise)}',
    );
  } else {
    b.writeln('${l.t('bill_previous')}: ${Money.format(bill.previousPaise)}');
  }
  b
    ..writeln('${l.t('bill_payable')}: ${Money.format(bill.payablePaise)}')
    ..writeln('${l.t('bill_paid')}: ${Money.format(bill.paidPaise)}');
  if (bill.remainingPaise < 0) {
    b.writeln('*${l.t('wa_advance')}: ${Money.format(bill.advancePaise)}*');
  } else {
    b.writeln('*${l.t('wa_remaining')}: ${Money.format(bill.remainingPaise)}*');
  }
  b
    ..writeln(sep)
    ..write(l.t('wa_thanks'));
  return b.toString();
}
