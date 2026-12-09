import 'package:flutter/foundation.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import '../../core/utils/dairy_math.dart';
import '../models/customer.dart';
import '../models/customer_delivery.dart';
import '../models/enums.dart';
import '../models/expense.dart';
import '../models/farm.dart';
import '../models/monthly_invoice.dart';
import '../models/payment.dart';
import 'billing_engine.dart';

class PdfExportService {
  const PdfExportService._();

  static String _pdfMoney(int paise) {
    final formatted = DairyMath.formatPaise(paise, showZeroDecimals: true);
    return formatted.replaceAll('₹', 'Rs. ');
  }

  /// Generates an itemized monthly invoice PDF with snapshot totals and live balance.
  static Future<Uint8List> generateInvoicePdf({
    required Farm farm,
    required Customer customer,
    required MonthlyInvoice invoice,
    required LiveBillSummary liveSummary,
    required List<CustomerDelivery> monthDeliveries,
  }) async {
    final doc = pw.Document();
    final parsed = DairyMath.parsePeriodKey(invoice.periodKey);
    final monthLabel = DairyMath.formatMonthYear(parsed.year, parsed.month);
    final daysCount = DairyMath.daysInMonth(parsed.year, parsed.month);

    final byDate = <String, List<CustomerDelivery>>{};
    for (final d in monthDeliveries) {
      if (d.customerId == customer.id &&
          d.periodKey == invoice.periodKey &&
          d.status.isBillable) {
        byDate.putIfAbsent(d.dateKey, () => []).add(d);
      }
    }
    if (byDate.isEmpty) {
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

    final tableRows = <List<String>>[];
    for (var day = 1; day <= daysCount; day++) {
      final key = DairyMath.dateKey(DateTime(parsed.year, parsed.month, day));
      final dayStr = '$day ${DairyMath.formatShortMonthYear(parsed.year, parsed.month).split(' ').first}';
      final entries = byDate[key];
      if (entries == null || entries.isEmpty) {
        tableRows.add([dayStr, 'No delivery.', '-', '-', '-']);
      } else {
        entries.sort((a, b) => a.shift == MilkShift.morning ? -1 : 1);
        for (final e in entries) {
          tableRows.add([
            dayStr,
            e.shift == MilkShift.morning ? 'Morning' : 'Evening',
            DairyMath.formatMlAsLitres(e.quantityMl),
            _pdfMoney(e.ratePerLitrePaise),
            _pdfMoney(e.lineChargePaise),
          ]);
        }
      }
    }

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: [
                  pw.Text(
                    farm.name,
                    style: pw.TextStyle(
                      fontSize: 20,
                      fontWeight: pw.FontWeight.bold,
                      color: PdfColor.fromInt(0xFF1B5E20),
                    ),
                  ),
                  if (farm.address.isNotEmpty) pw.Text(farm.address),
                  if (farm.phoneNumber.isNotEmpty)
                    pw.Text('Phone: ${farm.phoneNumber}'),
                ],
              ),
              pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: [
                  pw.Text(
                    'MILK INVOICE',
                    style: pw.TextStyle(
                      fontSize: 16,
                      fontWeight: pw.FontWeight.bold,
                    ),
                  ),
                  pw.Text('Invoice No: ${invoice.invoiceNumber}'),
                  pw.Text('Period: $monthLabel'),
                  pw.Text(
                    'Issue Date: ${DairyMath.formatDateDisplay(invoice.issueDate)}',
                  ),
                  pw.Text(
                    'Due Date: ${DairyMath.formatDateDisplay(invoice.dueDate)}',
                  ),
                ],
              ),
            ],
          ),
          pw.SizedBox(height: 14),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFFF6F4EE),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Row(
              mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
              children: [
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Bill To: ${customer.name}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    if (customer.customerNumber.isNotEmpty)
                      pw.Text('Customer No: ${customer.customerNumber}'),
                    if (customer.address.isNotEmpty)
                      pw.Text(customer.address),
                    if (customer.phone.isNotEmpty)
                      pw.Text('Phone: ${customer.phone}'),
                  ],
                ),
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.end,
                  children: [
                    pw.Text(
                      'Status: ${invoice.effectiveStatus(DateTime.now()).name.toUpperCase()}',
                      style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
                    ),
                    pw.Text(
                      'Total Litres: ${DairyMath.formatMlAsLitres(invoice.totalLitresMl)}',
                    ),
                  ],
                ),
              ],
            ),
          ),
          pw.SizedBox(height: 14),
          pw.TableHelper.fromTextArray(
            headers: const ['Date', 'Shift', 'Qty', 'Rate/L', 'Amount'],
            data: tableRows,
            headerStyle: pw.TextStyle(
              fontWeight: pw.FontWeight.bold,
              color: PdfColors.white,
              fontSize: 9,
            ),
            headerDecoration: pw.BoxDecoration(
              color: PdfColor.fromInt(0xFF1B5E20),
            ),
            cellStyle: const pw.TextStyle(fontSize: 9),
            cellPadding: const pw.EdgeInsets.symmetric(
              horizontal: 6,
              vertical: 3,
            ),
            cellAlignments: {
              2: pw.Alignment.centerRight,
              3: pw.Alignment.centerRight,
              4: pw.Alignment.centerRight,
            },
          ),
          pw.SizedBox(height: 16),
          pw.Container(
            padding: const pw.EdgeInsets.all(10),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: PdfColors.grey400),
              borderRadius: pw.BorderRadius.circular(4),
            ),
            child: pw.Column(
              crossAxisAlignment: pw.CrossAxisAlignment.stretch,
              children: [
                _summaryRow(
                  'New Milk Charges ($monthLabel)',
                  _pdfMoney(invoice.newMilkChargesPaise),
                ),
                if (invoice.adjustmentsPaise != 0)
                  _summaryRow(
                    'Adjustments',
                    _pdfMoney(invoice.adjustmentsPaise),
                  ),
                _summaryRow(
                  'Issue Snapshot Previous Balance',
                  _pdfMoney(invoice.previousBalanceSnapshotPaise),
                ),
                _summaryRow(
                  'Issue Snapshot Total Due',
                  _pdfMoney(invoice.snapshotTotalDuePaise),
                ),
                pw.Divider(),
                pw.Text(
                  'Live Balance Summary (as of ${DairyMath.formatDateDisplay(DateTime.now())})',
                  style: pw.TextStyle(
                    fontWeight: pw.FontWeight.bold,
                    fontSize: 10,
                  ),
                ),
                pw.SizedBox(height: 4),
                _summaryRow(
                  'Outstanding on Earlier Bills',
                  _pdfMoney(liveSummary.earlierUnpaidTotalPaise),
                ),
                for (final prev in liveSummary.earlierUnpaidBills)
                  _summaryRow(
                    '  - ${prev.periodKey} (${prev.invoiceNumber})',
                    _pdfMoney(prev.remainingPaise),
                  ),
                _summaryRow(
                  'Payments / Credits Applied ($monthLabel)',
                  '-${_pdfMoney(liveSummary.paymentsAppliedToCurrentPaise)}',
                ),
                pw.Divider(),
                _summaryRow(
                  'LIVE AMOUNT PAYABLE',
                  _pdfMoney(liveSummary.amountPayablePaise),
                  bold: true,
                ),
              ],
            ),
          ),
        ],
      ),
    );

    return doc.save();
  }

  static pw.Widget _summaryRow(String label, String value, {bool bold = false}) {
    final style = pw.TextStyle(
      fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
      fontSize: bold ? 11 : 9.5,
    );
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 2),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: [
          pw.Text(label, style: style),
          pw.Text(value, style: style),
        ],
      ),
    );
  }

  /// Generates a customer ledger statement PDF for the selected date range.
  static Future<Uint8List> generateCustomerStatementPdf({
    required Farm farm,
    required Customer customer,
    required DateTime startDate,
    required DateTime endDate,
    required List<CustomerDelivery> deliveries,
    required List<MonthlyInvoice> invoices,
    required List<Payment> payments,
    required int liveOutstandingPaise,
  }) async {
    final doc = pw.Document();
    final periodDeliveries = deliveries
        .where((d) {
          final dt = DairyMath.parseDateKey(d.dateKey);
          return d.customerId == customer.id &&
              d.status.isBillable &&
              !dt.isBefore(startDate) &&
              !dt.isAfter(endDate);
        })
        .toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    final periodPayments = payments
        .where((p) =>
            !p.reversed &&
            p.customerId == customer.id &&
            !p.paymentDate.isBefore(startDate) &&
            !p.paymentDate.isAfter(endDate))
        .toList()
      ..sort((a, b) => a.paymentDate.compareTo(b.paymentDate));

    final totalMl = periodDeliveries.fold<int>(0, (s, d) => s + d.quantityMl);
    final totalCharges =
        periodDeliveries.fold<int>(0, (s, d) => s + d.lineChargePaise);
    final totalPaid =
        periodPayments.fold<int>(0, (s, p) => s + p.amountPaise);

    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (ctx) => [
          pw.Text(
            '${farm.name} — Customer Statement',
            style: pw.TextStyle(
              fontSize: 18,
              fontWeight: pw.FontWeight.bold,
              color: PdfColor.fromInt(0xFF1B5E20),
            ),
          ),
          pw.SizedBox(height: 6),
          pw.Text('Customer: ${customer.name} (${customer.phone})'),
          pw.Text(
            'Period: ${DairyMath.formatDateDisplay(startDate)} to ${DairyMath.formatDateDisplay(endDate)}',
          ),
          pw.Text('Current Live Outstanding: ${_pdfMoney(liveOutstandingPaise)}'),
          pw.SizedBox(height: 12),
          _summaryRow('Total Milk Delivered', DairyMath.formatMlAsLitres(totalMl)),
          _summaryRow('Total Milk Charges', _pdfMoney(totalCharges)),
          _summaryRow('Payments Received', _pdfMoney(totalPaid)),
          pw.SizedBox(height: 12),
          pw.Text(
            'Deliveries (${periodDeliveries.length})',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          if (periodDeliveries.isEmpty)
            pw.Text('No confirmed deliveries in this period.')
          else
            pw.TableHelper.fromTextArray(
              headers: const ['Date', 'Shift', 'Litres', 'Rate/L', 'Amount'],
              data: periodDeliveries
                  .map((d) => [
                        d.dateKey,
                        d.shift.value,
                        DairyMath.formatMlAsLitres(d.quantityMl),
                        _pdfMoney(d.ratePerLitrePaise),
                        _pdfMoney(d.lineChargePaise),
                      ])
                  .toList(),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          pw.SizedBox(height: 14),
          pw.Text(
            'Payments (${periodPayments.length})',
            style: pw.TextStyle(fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 4),
          if (periodPayments.isEmpty)
            pw.Text('No payments recorded in this period.')
          else
            pw.TableHelper.fromTextArray(
              headers: const ['Date', 'Method', 'Reference', 'Amount'],
              data: periodPayments
                  .map((p) => [
                        DairyMath.dateKey(p.paymentDate),
                        p.method.displayLabel,
                        p.reference.isEmpty ? '-' : p.reference,
                        _pdfMoney(p.amountPaise),
                      ])
                  .toList(),
              cellStyle: const pw.TextStyle(fontSize: 9),
              headerStyle: pw.TextStyle(
                fontSize: 9,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
        ],
      ),
    );
    return doc.save();
  }

  /// Generates RFC-4180 CSV for a customer statement.
  static String buildCustomerStatementCsv({
    required Customer customer,
    required DateTime startDate,
    required DateTime endDate,
    required List<CustomerDelivery> deliveries,
    required List<Payment> payments,
  }) {
    final buf = StringBuffer()
      ..writeln('Type,Date,Details,Quantity_L,Rate_INR,Debit_INR,Credit_INR');

    final periodDeliveries = deliveries
        .where((d) {
          final dt = DairyMath.parseDateKey(d.dateKey);
          return d.customerId == customer.id &&
              d.status.isBillable &&
              !dt.isBefore(startDate) &&
              !dt.isAfter(endDate);
        })
        .toList()
      ..sort((a, b) => a.dateKey.compareTo(b.dateKey));

    for (final d in periodDeliveries) {
      buf.writeln([
        'Delivery',
        d.dateKey,
        '${d.shift.value} milk',
        DairyMath.mlToInputString(d.quantityMl),
        DairyMath.paiseToInputString(d.ratePerLitrePaise),
        DairyMath.paiseToInputString(d.lineChargePaise),
        '0',
      ].map(DairyMath.csvCell).join(','));
    }

    final periodPayments = payments
        .where((p) =>
            !p.reversed &&
            p.customerId == customer.id &&
            !p.paymentDate.isBefore(startDate) &&
            !p.paymentDate.isAfter(endDate))
        .toList()
      ..sort((a, b) => a.paymentDate.compareTo(b.paymentDate));

    for (final p in periodPayments) {
      buf.writeln([
        'Payment',
        DairyMath.dateKey(p.paymentDate),
        '${p.method.displayLabel} ${p.reference}'.trim(),
        '',
        '',
        '0',
        DairyMath.paiseToInputString(p.amountPaise),
      ].map(DairyMath.csvCell).join(','));
    }

    return buf.toString();
  }

  /// Generates CSV for filtered farm cashflow & sales reports.
  static String buildFarmReportCsv({
    required DateTime startDate,
    required DateTime endDate,
    required List<CustomerDelivery> deliveries,
    required List<Payment> payments,
    required List<Expense> expenses,
    required Map<String, String> customerNames,
  }) {
    final buf = StringBuffer()
      ..writeln('RecordType,Date,PartyOrCategory,Details,Litres,Amount_INR');

    for (final d in deliveries) {
      final dt = DairyMath.parseDateKey(d.dateKey);
      if (!d.status.isBillable || dt.isBefore(startDate) || dt.isAfter(endDate)) {
        continue;
      }
      buf.writeln([
        'Delivery',
        d.dateKey,
        customerNames[d.customerId] ?? d.customerId,
        d.shift.value,
        DairyMath.mlToInputString(d.quantityMl),
        DairyMath.paiseToInputString(d.lineChargePaise),
      ].map(DairyMath.csvCell).join(','));
    }

    for (final p in payments) {
      if (p.reversed ||
          p.paymentDate.isBefore(startDate) ||
          p.paymentDate.isAfter(endDate)) {
        continue;
      }
      buf.writeln([
        'Payment',
        DairyMath.dateKey(p.paymentDate),
        customerNames[p.customerId] ?? p.customerId,
        p.method.displayLabel,
        '',
        DairyMath.paiseToInputString(p.amountPaise),
      ].map(DairyMath.csvCell).join(','));
    }

    for (final e in expenses) {
      if (e.expenseDate.isBefore(startDate) || e.expenseDate.isAfter(endDate)) {
        continue;
      }
      buf.writeln([
        'Expense',
        DairyMath.dateKey(e.expenseDate),
        e.category.displayLabel,
        e.notes,
        '',
        '-${DairyMath.paiseToInputString(e.amountPaise)}',
      ].map(DairyMath.csvCell).join(','));
    }
    return buf.toString();
  }

  /// Shares or downloads a PDF via the platform sheet (mobile) or browser/desktop save/print.
  static Future<void> shareOrDownloadPdf(
    Uint8List bytes, {
    required String filename,
  }) async {
    if (kIsWeb) {
      await Printing.sharePdf(bytes: bytes, filename: filename);
      return;
    }
    await Printing.sharePdf(bytes: bytes, filename: filename);
  }

  static Future<void> printPdf(Uint8List bytes, {required String title}) async {
    await Printing.layoutPdf(
      name: title,
      onLayout: (_) async => bytes,
    );
  }
}
