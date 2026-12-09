import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/monthly_invoice.dart';
import '../../../domain/models/payment.dart';
import '../../../domain/services/billing_engine.dart';
import '../../../domain/services/pdf_export_service.dart';
import '../../../state/app_cubit.dart';
import '../../widgets/status_badge.dart';
import 'whatsapp_bill_sheet.dart';

class InvoiceDetailScreen extends StatelessWidget {
  const InvoiceDetailScreen({
    super.key,
    required this.invoiceId,
    this.embedded = false,
  });

  final String invoiceId;
  final bool embedded;

  Future<void> _showPaymentDialog(
    BuildContext context, {
    required Customer customer,
    required MonthlyInvoice invoice,
    required int prefillPaise,
    required bool isMarkAsPaid,
  }) async {
    final amountCtrl = TextEditingController(
      text: DairyMath.paiseToInputString(prefillPaise),
    );
    final refCtrl = TextEditingController();
    final notesCtrl = TextEditingController(
      text: isMarkAsPaid ? 'Full settlement for ${invoice.invoiceNumber}' : '',
    );
    var method = PaymentMethod.upi;
    var payDate = DateTime.now();
    final idempotencyKey = const Uuid().v4();

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text(
            isMarkAsPaid
                ? 'Confirm Mark as Paid'
                : 'Record Payment — ${customer.name}',
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Invoice: ${invoice.invoiceNumber} (${invoice.periodKey}) • Remaining: ${DairyMath.formatPaise(invoice.remainingPaise)}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount (₹) *',
                    prefixText: '₹ ',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<PaymentMethod>(
                  value: method,
                  decoration: const InputDecoration(labelText: 'Method'),
                  items: PaymentMethod.values
                      .map((m) => DropdownMenuItem(
                            value: m,
                            child: Text(m.displayLabel),
                          ))
                      .toList(),
                  onChanged: (v) => setDlg(() => method = v ?? PaymentMethod.upi),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('Date: ${DairyMath.formatDateDisplay(payDate)}'),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: payDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 7)),
                        );
                        if (picked != null) setDlg(() => payDate = picked);
                      },
                      child: const Text('Change'),
                    ),
                  ],
                ),
                TextField(
                  controller: refCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Reference / UPI ID (optional)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(isMarkAsPaid ? 'Confirm Paid' : 'Confirm & Record'),
            ),
          ],
        ),
      ),
    );

    if (confirmed == true && context.mounted) {
      final paise = DairyMath.parseRupeesToPaise(amountCtrl.text);
      if (paise == null || paise <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid positive amount.')),
        );
      } else {
        final res = await context.read<AppCubit>().recordPayment(
              customerId: customer.id,
              amountPaise: paise,
              paymentDate: payDate,
              method: method,
              reference: refCtrl.text,
              notes: notesCtrl.text,
              targetInvoiceId: invoice.id,
              idempotencyKey: idempotencyKey,
            );
        if (res != null && context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(res.wasDuplicate
                  ? 'Duplicate payment ignored safely.'
                  : 'Payment of ${DairyMath.formatPaise(paise)} recorded.'),
            ),
          );
        }
      }
    }
    amountCtrl.dispose();
    refCtrl.dispose();
    notesCtrl.dispose();
  }

  Future<void> _showCorrectionDialog(
      BuildContext context, MonthlyInvoice invoice) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Correct Invoice ${invoice.invoiceNumber}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'The original finalized invoice record is preserved in audit history. Re-syncs confirmed deliveries for this month.',
            ),
            const SizedBox(height: 12),
            TextField(
              controller: reasonCtrl,
              decoration:
                  const InputDecoration(labelText: 'Correction Reason *'),
              maxLines: 2,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Apply Correction'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppCubit>().correctInvoice(
            invoiceId: invoice.id,
            reason: reasonCtrl.text,
          );
    }
    reasonCtrl.dispose();
  }

  Future<void> _showReversalDialog(BuildContext context, Payment payment) async {
    final reasonCtrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Reverse Payment ${DairyMath.formatPaise(payment.amountPaise)}'),
        content: TextField(
          controller: reasonCtrl,
          decoration: const InputDecoration(
            labelText: 'Required Reason for Reversal *',
          ),
          maxLines: 2,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.overdue),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reverse Payment'),
          ),
        ],
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppCubit>().reversePayment(
            paymentId: payment.id,
            reason: reasonCtrl.text,
          );
    }
    reasonCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final farm = state.activeFarm;
        final invoice =
            state.invoices.where((i) => i.id == invoiceId).firstOrNull;
        if (farm == null || invoice == null) {
          return const Center(child: Text('Invoice not found.'));
        }
        final customer = state.customers
            .where((c) => c.id == invoice.customerId)
            .firstOrNull;
        if (customer == null) {
          return const Center(child: Text('Customer not found.'));
        }

        final live = BillingEngine.computeLiveSummary(
          invoice: invoice,
          customer: customer,
          allCustomerInvoices: state.invoices,
          allCustomerAdjustments: state.adjustments,
        );
        final status = invoice.effectiveStatus(DateTime.now());
        final isOwner = state.isOwner;
        final isOnline = state.syncStatus.isOnline;

        final relatedAllocIds = state.allocations
            .where((a) => a.invoiceId == invoice.id)
            .map((a) => a.paymentId)
            .toSet();
        final relatedPayments = state.payments
            .where((p) => relatedAllocIds.contains(p.id))
            .toList();

        Future<void> handlePdf({required bool printMode}) async {
          final bytes = await PdfExportService.generateInvoicePdf(
            farm: farm,
            customer: customer,
            invoice: invoice,
            liveSummary: live,
            monthDeliveries: state.deliveries,
          );
          if (printMode) {
            await PdfExportService.printPdf(bytes, title: invoice.invoiceNumber);
          } else {
            await PdfExportService.shareOrDownloadPdf(
              bytes,
              filename: '${invoice.invoiceNumber}.pdf',
            );
          }
        }

        final body = ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '${invoice.invoiceNumber} • ${invoice.periodKey}',
                                style: Theme.of(context)
                                    .textTheme
                                    .titleLarge
                                    ?.copyWith(fontWeight: FontWeight.bold),
                              ),
                              Text(
                                '${customer.name} • Due: ${DairyMath.formatDateDisplay(invoice.dueDate)}',
                                style: const TextStyle(
                                    color: AppColors.textSecondary),
                              ),
                            ],
                          ),
                        ),
                        StatusBadge.invoice(context, status),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                              backgroundColor: AppColors.whatsapp),
                          onPressed: () {
                            showModalBottomSheet<void>(
                              context: context,
                              isScrollControlled: true,
                              useSafeArea: true,
                              builder: (_) => WhatsAppBillSheet(
                                customerId: customer.id,
                                invoice: invoice,
                              ),
                            );
                          },
                          icon: const Icon(Icons.chat),
                          label: Text(l10n.sendBillOnWhatsApp),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => handlePdf(printMode: false),
                          icon: const Icon(Icons.picture_as_pdf),
                          label: const Text('PDF / Share'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => handlePdf(printMode: true),
                          icon: const Icon(Icons.print_outlined),
                          label: const Text('Print'),
                        ),
                      ],
                    ),
                    if (isOwner) ...[
                      const SizedBox(height: 10),
                      if (!isOnline)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 6),
                          child: Text(
                            'Offline: connect to record payments or correct finalized invoices.',
                            style: TextStyle(color: AppColors.pendingSync),
                          ),
                        ),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          if (invoice.remainingPaise > 0) ...[
                            FilledButton.icon(
                              onPressed: isOnline
                                  ? () => _showPaymentDialog(
                                        context,
                                        customer: customer,
                                        invoice: invoice,
                                        prefillPaise: invoice.remainingPaise,
                                        isMarkAsPaid: true,
                                      )
                                  : null,
                              icon: const Icon(Icons.check_circle),
                              label: Text(l10n.markAsPaid),
                            ),
                            OutlinedButton.icon(
                              onPressed: isOnline
                                  ? () => _showPaymentDialog(
                                        context,
                                        customer: customer,
                                        invoice: invoice,
                                        prefillPaise: invoice.remainingPaise,
                                        isMarkAsPaid: false,
                                      )
                                  : null,
                              icon: const Icon(Icons.payments_outlined),
                              label: Text(l10n.recordPayment),
                            ),
                          ],
                          OutlinedButton.icon(
                            onPressed: isOnline
                                ? () => _showCorrectionDialog(context, invoice)
                                : null,
                            icon: const Icon(Icons.edit_note),
                            label: const Text('Correct Invoice'),
                          ),
                        ],
                      ),
                    ] else
                      Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: Text(
                          l10n.t('owner_only_note'),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Live Account View vs Issue Snapshot
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Card(
                    color: AppColors.primaryContainer.withValues(alpha: 0.45),
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Live Account View (Current)',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          _kv('Earlier Unpaid Bills',
                              DairyMath.formatPaise(live.earlierUnpaidTotalPaise)),
                          for (final prev in live.earlierUnpaidBills)
                            _kv(
                              '  • ${prev.periodKey} (${prev.invoiceNumber})',
                              DairyMath.formatPaise(prev.remainingPaise),
                            ),
                          _kv('Current Milk Charges',
                              DairyMath.formatPaise(invoice.newMilkChargesPaise)),
                          if (invoice.adjustmentsPaise != 0)
                            _kv('Adjustments',
                                DairyMath.formatPaise(invoice.adjustmentsPaise)),
                          _kv(
                            'Payments / Credits Applied',
                            '-${DairyMath.formatPaise(live.paymentsAppliedToCurrentPaise)}',
                          ),
                          const Divider(),
                          _kv(
                            'Live Amount Payable',
                            DairyMath.formatPaise(live.amountPayablePaise),
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Original Issue Snapshot (Issued ${DairyMath.formatDateDisplay(invoice.issueDate)})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 8),
                    _kv('Previous Balance at Issue',
                        DairyMath.formatPaise(invoice.previousBalanceSnapshotPaise)),
                    _kv('New Milk Charges',
                        DairyMath.formatPaise(invoice.newMilkChargesPaise)),
                    _kv('Adjustments',
                        DairyMath.formatPaise(invoice.adjustmentsPaise)),
                    const Divider(),
                    _kv(
                      'Issue Snapshot Total Due',
                      DairyMath.formatPaise(invoice.snapshotTotalDuePaise),
                      bold: true,
                    ),
                    if (invoice.revision > 1) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Revision ${invoice.revision} — Correction History:',
                        style: const TextStyle(
                            fontWeight: FontWeight.w600, fontSize: 12),
                      ),
                      for (final ch in invoice.correctionHistory)
                        Text(
                          '• ${DairyMath.formatDateDisplay(ch.correctedAt)}: ${ch.reason} (${DairyMath.formatPaise(ch.previousNewChargesPaise)} → ${DairyMath.formatPaise(ch.updatedNewChargesPaise)})',
                          style: const TextStyle(fontSize: 12),
                        ),
                    ],
                  ],
                ),
              ),
            ),
            if (relatedPayments.isNotEmpty) ...[
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Payments Applied to This Bill',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 6),
                      for (final p in relatedPayments)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          title: Text(
                            '${DairyMath.formatPaise(p.amountPaise)} • ${p.method.displayLabel}${p.reversed ? ' (REVERSED)' : ''}',
                            style: TextStyle(
                              decoration:
                                  p.reversed ? TextDecoration.lineThrough : null,
                            ),
                          ),
                          subtitle: Text(
                            '${DairyMath.formatDateDisplay(p.paymentDate)}${p.reversalReason != null ? ' • Reversed: ${p.reversalReason}' : ''}',
                          ),
                          trailing: isOwner && !p.reversed && isOnline
                              ? TextButton(
                                  onPressed: () =>
                                      _showReversalDialog(context, p),
                                  child: const Text('Reverse',
                                      style:
                                          TextStyle(color: AppColors.overdue)),
                                )
                              : null,
                        ),
                    ],
                  ),
                ),
              ),
            ],
            const SizedBox(height: 10),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Itemized Deliveries (${invoice.lineItems.length} entries • ${DairyMath.formatMlAsLitres(invoice.totalLitresMl)})',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 6),
                    for (final item in invoice.lineItems)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(
                          '${item.dateKey} • ${item.shift == MilkShift.morning ? 'Morning' : 'Evening'}',
                        ),
                        subtitle: Text(
                          '${DairyMath.formatMlAsLitres(item.quantityMl)} @ ${DairyMath.formatPaise(item.ratePerLitrePaise)}/L',
                        ),
                        trailing: Text(
                          DairyMath.formatPaise(item.amountPaise),
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );

        if (embedded) return body;
        return Scaffold(
          appBar: AppBar(title: Text(invoice.invoiceNumber)),
          body: body,
        );
      },
    );
  }

  Widget _kv(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              label,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
