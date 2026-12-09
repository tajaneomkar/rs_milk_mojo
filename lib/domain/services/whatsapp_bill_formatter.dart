import '../../core/utils/dairy_math.dart';
import '../models/customer.dart';
import '../models/customer_delivery.dart';
import '../models/enums.dart';
import '../models/farm.dart';
import '../models/monthly_invoice.dart';
import 'billing_engine.dart';

/// Formats detailed monthly bills for WhatsApp sharing (text + wa.me URI).
class WhatsAppBillFormatter {
  WhatsAppBillFormatter._();

  /// Builds the full day-by-day WhatsApp bill message for a customer's monthly bill.
  ///
  /// Includes:
  /// - Farm name, customer name, invoice number, billing month, and due date.
  /// - Every calendar date in the selected month (1..daysInMonth); dates without
  ///   confirmed deliveries are explicitly marked "No delivery."
  /// - Total litres delivered and total milk charges for the month.
  /// - Previous unpaid balances listed by billing month and invoice number.
  /// - Payments/credits applied to the current invoice (if any).
  /// - Live Amount Payable = earlier unpaid + current charges - current payments/credits.
  static String buildDetailedBillMessage({
    required Farm farm,
    required Customer customer,
    required MonthlyInvoice invoice,
    required LiveBillSummary liveSummary,
    required List<CustomerDelivery> monthDeliveries,
    String locale = 'en',
  }) {
    final parsed = DairyMath.parsePeriodKey(invoice.periodKey);
    final daysCount = DairyMath.daysInMonth(parsed.year, parsed.month);
    final monthLabel = DairyMath.formatMonthYear(parsed.year, parsed.month, locale: locale);
    final dueLabel = DairyMath.formatDateDisplay(invoice.dueDate, locale: locale);

    final buf = StringBuffer()
      ..writeln('*${farm.name}*')
      ..writeln('Milk Bill — $monthLabel')
      ..writeln('Customer: ${customer.name}')
      ..writeln('Invoice No: ${invoice.invoiceNumber}')
      ..writeln('Due Date: $dueLabel')
      ..writeln('----------------------------------------');

    // Group billable deliveries by dateKey
    final byDate = <String, List<CustomerDelivery>>{};
    for (final d in monthDeliveries) {
      if (d.customerId == customer.id &&
          d.periodKey == invoice.periodKey &&
          d.status.isBillable) {
        byDate.putIfAbsent(d.dateKey, () => []).add(d);
      }
    }

    // Fallback to invoice line items if monthDeliveries wasn't passed
    if (byDate.isEmpty && invoice.lineItems.isNotEmpty) {
      for (final item in invoice.lineItems) {
        byDate.putIfAbsent(item.dateKey, () => []).add(
          CustomerDelivery(
            id: item.deliveryId,
            farmId: invoice.farmId,
            customerId: invoice.customerId,
            dateKey: item.dateKey,
            shift: item.shift,
            expectedMl: item.quantityMl,
            quantityMl: item.quantityMl,
            ratePerLitrePaise: item.ratePerLitrePaise,
            status: DeliveryStatus.delivered,
            recordedByUid: '',
            updatedAt: invoice.issueDate,
          ),
        );
      }
    }

    for (var day = 1; day <= daysCount; day++) {
      final date = DateTime(parsed.year, parsed.month, day);
      final key = DairyMath.dateKey(date);
      final dayStr = day.toString().padLeft(2, '0');
      final shortMonth = DairyMath.formatShortMonthYear(parsed.year, parsed.month).split(' ').first;
      final entries = byDate[key];

      if (entries == null || entries.isEmpty) {
        buf.writeln('$dayStr $shortMonth: No delivery.');
      } else {
        entries.sort((a, b) => a.shift == MilkShift.morning ? -1 : 1);
        final parts = <String>[];
        var dayTotalPaise = 0;
        for (final e in entries) {
          final shiftTag = e.shift == MilkShift.morning ? 'AM' : 'PM';
          final qty = DairyMath.formatMlAsLitres(e.quantityMl);
          final rate = DairyMath.formatPaise(e.ratePerLitrePaise);
          dayTotalPaise += e.lineChargePaise;
          parts.add('$shiftTag $qty @ $rate/L');
        }
        buf.writeln(
          '$dayStr $shortMonth: ${parts.join(', ')} = ${DairyMath.formatPaise(dayTotalPaise)}',
        );
      }
    }

    buf
      ..writeln('----------------------------------------')
      ..writeln('Total Litres: ${DairyMath.formatMlAsLitres(invoice.totalLitresMl)}')
      ..writeln('Milk Charges ($monthLabel): ${DairyMath.formatPaise(invoice.newMilkChargesPaise)}');

    if (invoice.adjustmentsPaise != 0) {
      buf.writeln('Adjustments: ${DairyMath.formatPaise(invoice.adjustmentsPaise)}');
    }

    if (liveSummary.earlierUnpaidBills.isNotEmpty ||
        liveSummary.earlierOpenAdjustments.isNotEmpty) {
      buf.writeln('');
      buf.writeln('Previous Unpaid Balances:');
      for (final prev in liveSummary.earlierUnpaidBills) {
        final p = DairyMath.parsePeriodKey(prev.periodKey);
        final pLabel = DairyMath.formatShortMonthYear(p.year, p.month);
        buf.writeln(
          '• $pLabel (${prev.invoiceNumber}): ${DairyMath.formatPaise(prev.remainingPaise)}',
        );
      }
      for (final adj in liveSummary.earlierOpenAdjustments) {
        buf.writeln(
          '• ${adj.reason.isEmpty ? 'Opening/Prior Adj.' : adj.reason}: ${DairyMath.formatPaise(adj.remainingPaise)}',
        );
      }
    }

    if (liveSummary.paymentsAppliedToCurrentPaise > 0) {
      buf.writeln(
        'Payments / Credits Applied ($monthLabel): -${DairyMath.formatPaise(liveSummary.paymentsAppliedToCurrentPaise)}',
      );
    }

    buf
      ..writeln('----------------------------------------')
      ..writeln('*Amount Payable: ${DairyMath.formatPaise(liveSummary.amountPayablePaise)}*');

    if (liveSummary.customerAvailableCreditPaise > 0 &&
        liveSummary.amountPayablePaise == 0) {
      buf.writeln(
        'Available Advance Credit: ${DairyMath.formatPaise(liveSummary.customerAvailableCreditPaise)}',
      );
    }

    if (farm.phoneNumber.trim().isNotEmpty) {
      buf.writeln('Queries: ${farm.phoneNumber}');
    }

    return buf.toString();
  }

  /// Builds a verified `https://wa.me/<digits>?text=...` URI.
  static Uri? buildWhatsAppUri({
    required String? phoneOrWhatsApp,
    required String message,
  }) {
    final digits = DairyMath.normalizeWhatsAppDigits(phoneOrWhatsApp);
    if (digits == null) return null;
    return Uri.https('wa.me', '/$digits', {'text': message});
  }
}
