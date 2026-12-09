import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/monthly_invoice.dart';
import '../../../domain/services/billing_engine.dart';
import '../../../domain/services/pdf_export_service.dart';
import '../../../domain/services/whatsapp_bill_formatter.dart';
import '../../../state/app_cubit.dart';

class WhatsAppBillSheet extends StatefulWidget {
  const WhatsAppBillSheet({
    super.key,
    required this.customerId,
    required this.invoice,
  });

  final String customerId;
  final MonthlyInvoice invoice;

  @override
  State<WhatsAppBillSheet> createState() => _WhatsAppBillSheetState();
}

class _WhatsAppBillSheetState extends State<WhatsAppBillSheet> {
  final _waCtrl = TextEditingController();
  bool _savingWa = false;
  bool _refreshing = false;
  late int _year;
  late int _month;

  @override
  void initState() {
    super.initState();
    final parsed = DairyMath.parsePeriodKey(widget.invoice.periodKey);
    _year = parsed.year;
    _month = parsed.month;
    final state = context.read<AppCubit>().state;
    final customer =
        state.customers.where((c) => c.id == widget.customerId).firstOrNull;
    _waCtrl.text = customer?.effectiveWhatsAppNumber ?? '';
    _refreshLatestSummary();
  }

  @override
  void dispose() {
    _waCtrl.dispose();
    super.dispose();
  }

  Future<void> _refreshLatestSummary() async {
    setState(() => _refreshing = true);
    await context.read<AppCubit>().refreshActiveFarm();
    if (mounted) setState(() => _refreshing = false);
  }

  Future<void> _saveWhatsAppNumber() async {
    final raw = _waCtrl.text.trim();
    if (DairyMath.normalizeWhatsAppDigits(raw) == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Enter a valid 10-digit or international WhatsApp number.'),
        ),
      );
      return;
    }
    final cubit = context.read<AppCubit>();
    final customer = cubit.state.customers
        .where((c) => c.id == widget.customerId)
        .firstOrNull;
    if (customer == null) return;
    setState(() => _savingWa = true);
    await cubit.saveCustomer(customer.copyWith(whatsappNumber: raw));
    if (mounted) {
      setState(() => _savingWa = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('WhatsApp number saved.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final farm = state.activeFarm;
        final customer = state.customers
            .where((c) => c.id == widget.customerId)
            .firstOrNull;
        if (farm == null || customer == null) {
          return const SizedBox(height: 200, child: Center(child: Text('Not found')));
        }

        final periodKey = DairyMath.periodKey(_year, _month);
        final activeInvoice = state.invoices
                .where(
                    (i) => i.customerId == customer.id && i.periodKey == periodKey)
                .firstOrNull ??
            (widget.invoice.periodKey == periodKey
                ? widget.invoice
                : context.read<AppCubit>().buildDraftForCustomer(
                      customer,
                      _year,
                      _month,
                    ));

        final liveSummary = BillingEngine.computeLiveSummary(
          invoice: activeInvoice,
          customer: customer,
          allCustomerInvoices: state.invoices,
          allCustomerAdjustments: state.adjustments,
        );

        final message = WhatsAppBillFormatter.buildDetailedBillMessage(
          farm: farm,
          customer: customer,
          invoice: activeInvoice,
          liveSummary: liveSummary,
          monthDeliveries: state.deliveries,
          locale: state.locale.languageCode,
        );

        final savedWa = customer.effectiveWhatsAppNumber;
        final canOpenWa =
            DairyMath.normalizeWhatsAppDigits(_waCtrl.text.trim()) != null;

        Future<void> openWhatsApp() async {
          // Refresh payment & balance summary right before sharing
          await _refreshLatestSummary();
          if (!context.mounted) return;
          final latestState = context.read<AppCubit>().state;
          final latestCustomer = latestState.customers
              .where((c) => c.id == widget.customerId)
              .firstOrNull ?? customer;
          final latestInv = latestState.invoices
                  .where((i) =>
                      i.customerId == customer.id && i.periodKey == periodKey)
                  .firstOrNull ??
              activeInvoice;
          final latestLive = BillingEngine.computeLiveSummary(
            invoice: latestInv,
            customer: latestCustomer,
            allCustomerInvoices: latestState.invoices,
            allCustomerAdjustments: latestState.adjustments,
          );
          final freshMessage = WhatsAppBillFormatter.buildDetailedBillMessage(
            farm: farm,
            customer: latestCustomer,
            invoice: latestInv,
            liveSummary: latestLive,
            monthDeliveries: latestState.deliveries,
            locale: latestState.locale.languageCode,
          );

          final inputNum = _waCtrl.text.trim();
          if (inputNum != savedWa &&
              DairyMath.normalizeWhatsAppDigits(inputNum) != null) {
            await context
                .read<AppCubit>()
                .saveCustomer(latestCustomer.copyWith(whatsappNumber: inputNum));
          }

          final uri = WhatsAppBillFormatter.buildWhatsAppUri(
            phoneOrWhatsApp: inputNum,
            message: freshMessage,
          );
          if (uri == null) {
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Please enter a valid WhatsApp number first.')),
              );
            }
            return;
          }
          await Clipboard.setData(ClipboardData(text: freshMessage));
          final launched = await launchUrl(
            uri,
            mode: LaunchMode.externalApplication,
          );
          if (!launched && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Could not open WhatsApp app directly. Bill text copied to clipboard!',
                ),
              ),
            );
          }
        }

        Future<void> sharePdf() async {
          final bytes = await PdfExportService.generateInvoicePdf(
            farm: farm,
            customer: customer,
            invoice: activeInvoice,
            liveSummary: liveSummary,
            monthDeliveries: state.deliveries,
          );
          await PdfExportService.shareOrDownloadPdf(
            bytes,
            filename: '${activeInvoice.invoiceNumber}_${customer.name.replaceAll(' ', '_')}.pdf',
          );
        }

        final now = DateTime.now();

        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.9,
          maxChildSize: 0.95,
          minChildSize: 0.5,
          builder: (context, scrollCtrl) => Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.chat, color: AppColors.whatsapp),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.sendBillOnWhatsApp,
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                    ),
                    if (_refreshing)
                      const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                // Month/Year selector
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _month,
                        decoration: const InputDecoration(
                          labelText: 'Month',
                          isDense: true,
                        ),
                        items: List.generate(
                          12,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(
                              DairyMath.formatShortMonthYear(_year, i + 1)
                                  .split(' ')
                                  .first,
                            ),
                          ),
                        ),
                        onChanged: (v) => setState(() => _month = v ?? _month),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: DropdownButtonFormField<int>(
                        value: _year,
                        decoration: const InputDecoration(
                          labelText: 'Year',
                          isDense: true,
                        ),
                        items: [now.year - 2, now.year - 1, now.year, now.year + 1]
                            .map((y) =>
                                DropdownMenuItem(value: y, child: Text('$y')))
                            .toList(),
                        onChanged: (v) => setState(() => _year = v ?? _year),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // WhatsApp number confirmation / quick-add
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _waCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: 'Customer WhatsApp Number *',
                          hintText: 'e.g. 9822100001',
                          prefixIcon: const Icon(Icons.phone_android),
                          helperText: savedWa.isEmpty
                              ? 'No WhatsApp number saved. Enter and save below.'
                              : 'Confirmed number for ${customer.name}',
                        ),
                        onChanged: (_) => setState(() {}),
                      ),
                    ),
                    const SizedBox(width: 8),
                    OutlinedButton(
                      onPressed: _savingWa ? null : _saveWhatsAppNumber,
                      child: Text(_savingWa ? 'Saving...' : 'Save No.'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                // Live balance highlight
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.primaryContainer,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Live Amount Payable:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        DairyMath.formatPaise(liveSummary.amountPayablePaise),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: AppColors.primary,
                        ),
                      ),
                    ],
                  ),
                ),
                if (activeInvoice.status == InvoiceStatus.draft)
                  const Padding(
                    padding: EdgeInsets.only(top: 6),
                    child: Text(
                      'Note: This month is currently a Draft preview (not finalized yet).',
                      style: TextStyle(color: AppColors.partial, fontSize: 12),
                    ),
                  ),
                const SizedBox(height: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceVariant,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: SingleChildScrollView(
                      controller: scrollCtrl,
                      child: SelectableText(
                        message,
                        style: const TextStyle(
                          fontFamily: 'monospace',
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.whatsapp,
                      ),
                      onPressed: canOpenWa ? openWhatsApp : null,
                      icon: const Icon(Icons.send),
                      label: const Text('Open WhatsApp'),
                    ),
                    OutlinedButton.icon(
                      onPressed: sharePdf,
                      icon: const Icon(Icons.picture_as_pdf),
                      label: const Text('Share / Download PDF'),
                    ),
                    OutlinedButton.icon(
                      onPressed: () async {
                        await Clipboard.setData(ClipboardData(text: message));
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Bill text copied to clipboard.')),
                          );
                        }
                      },
                      icon: const Icon(Icons.copy),
                      label: const Text('Copy Text'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
