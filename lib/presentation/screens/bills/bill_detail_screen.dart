import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/billing/billing.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/payment.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import 'bill_pdf.dart';
import 'bill_text.dart';
import 'payment_sheet.dart';

/// One customer's bill for one month, with payment, WhatsApp and PDF actions.
class BillDetailScreen extends StatefulWidget {
  const BillDetailScreen({
    super.key,
    required this.customerId,
    required this.month,
  });

  final String customerId;
  final Month month;

  @override
  State<BillDetailScreen> createState() => _BillDetailScreenState();
}

class _BillDetailScreenState extends State<BillDetailScreen> {
  bool _loading = true;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final cubit = context.read<FarmCubit>();
    try {
      await Future.wait([
        cubit.loadMilkMonth(widget.month),
        cubit.loadPayments(widget.month),
      ]);
    } catch (e) {
      _error = e;
    }
    if (mounted) setState(() => _loading = false);
  }

  List<BillLine> _lines() => Billing.linesFor(
    widget.customerId,
    context.read<FarmCubit>().milkDays(widget.month),
  );

  String _text(CustomerBill bill) => buildBillText(
    l: context.l10n,
    farm: context.read<FarmCubit>().farm,
    bill: bill,
    lines: _lines(),
  );

  Future<void> _copy(CustomerBill bill) async {
    await Clipboard.setData(ClipboardData(text: _text(bill)));
    if (mounted) showSuccess(context, context.tr('wa_copied'));
  }

  Future<void> _openWhatsApp(CustomerBill bill) async {
    final cubit = context.read<FarmCubit>();
    var customer = cubit.customer(widget.customerId)!;
    var number = Phone.normalizeIndian(customer.phone);
    if (number == null) {
      final entered = await showDialog<String>(
        context: context,
        builder: (_) => _PhoneDialog(initial: customer.phone),
      );
      if (entered == null || !mounted) return;
      customer = await cubit.saveCustomer(
        customer.copyWith(phone: Phone.tenDigits(entered)),
      );
      if (!mounted) return;
      number = Phone.normalizeIndian(customer.phone);
    }
    final text = Uri.encodeComponent(
      _text(cubit.bill(customer, widget.month) ?? bill),
    );
    final mobile =
        !kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS);
    final uris = [
      if (mobile) Uri.parse('whatsapp://send?phone=$number&text=$text'),
      Uri.parse('https://wa.me/$number?text=$text'),
    ];
    for (final uri in uris) {
      try {
        if (await launchUrl(uri, mode: LaunchMode.externalApplication)) {
          if (mounted) showSuccess(context, context.tr('wa_opened'));
          return;
        }
      } catch (_) {
        // Try the next way of opening WhatsApp.
      }
    }
    throw const AppException('wa_failed');
  }

  Future<BillPdfResult> _makePdf(CustomerBill bill) => BillPdf.generate(
    l: context.l10n,
    farm: context.read<FarmCubit>().farm,
    bill: bill,
    lines: _lines(),
  );

  Future<void> _markPaid(Customer customer, int amount) async {
    final l = context.l10n;
    final ok = await confirmAction(
      context,
      title: l.t('bill_mark_paid'),
      message: l.t('bill_mark_paid_confirm', {'amount': Money.format(amount)}),
      confirmLabel: l.t('confirm'),
    );
    if (!ok || !mounted) return;
    await context.read<FarmCubit>().addPayment(
      customer: customer,
      billMonth: widget.month,
      amountPaise: amount,
      date: Dates.today(),
      method: PaymentMethod.cash,
    );
    if (mounted) showSuccess(context, context.tr('pay_x_recorded'));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('bill_detail_title'))),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, _) {
          if (_loading) return const LoadingView();
          if (_error != null) {
            return ErrorView(
              message: errorMessage(context, _error!),
              onRetry: _load,
            );
          }
          final cubit = context.read<FarmCubit>();
          final customer = cubit.customer(widget.customerId);
          if (customer == null) {
            return EmptyState(
              icon: Icons.person_off_outlined,
              title: l.t('bill_customer_missing'),
            );
          }
          final bill = cubit.bill(customer, widget.month);
          if (bill == null) {
            return EmptyState(
              icon: Icons.event_busy_rounded,
              title: l.t('bill_before_start'),
            );
          }
          final lines = _lines();
          final payments = (cubit.payments(widget.month) ?? const <Payment>[])
              .where((p) => p.customerId == customer.id)
              .toList();
          final collectable = collectableFor(cubit, customer, widget.month);
          final twoShifts = lines.map((e) => e.shift).toSet().length > 1;
          return ListView(
            padding: pagePadding(context, top: 4, bottom: 32),
            children: [
              PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SectionCard(
                      color: AppColors.primaryLight,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            customer.name,
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            l.monthYear(widget.month),
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          Text(
                            '${cubit.farm.dairyName} • ${cubit.farm.farmerName}',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: l.t('bill_summary'),
                      trailing: StatusChip(status: bill.status, dense: true),
                      child: Column(
                        children: [
                          InfoRow(
                            label: l.t('bill_total_milk'),
                            value: qtyText(l, bill.milkMl),
                          ),
                          InfoRow(
                            label: l.t('bill_milk_amount'),
                            value: Money.format(bill.milkPaise),
                          ),
                          InfoRow(
                            label: l.t(
                              bill.previousPaise < 0
                                  ? 'bill_previous_advance'
                                  : 'bill_previous',
                            ),
                            value: Money.format(bill.previousPaise.abs()),
                          ),
                          const Divider(),
                          InfoRow(
                            label: l.t('bill_payable'),
                            value: Money.format(bill.payablePaise),
                            bold: true,
                          ),
                          InfoRow(
                            label: l.t('bill_paid'),
                            value: Money.format(bill.paidPaise),
                          ),
                          const Divider(),
                          InfoRow(
                            label: l.t(
                              bill.remainingPaise < 0
                                  ? 'bill_advance'
                                  : 'bill_remaining',
                            ),
                            value: Money.format(bill.remainingPaise.abs()),
                            bold: true,
                            big: true,
                            valueColor: bill.remainingPaise > 0
                                ? AppColors.error
                                : AppColors.success,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () => showPaymentSheet(
                        context,
                        customer: customer,
                        billMonth: widget.month,
                      ),
                      icon: const Icon(Icons.payments_outlined),
                      label: Text(
                        l.t('bill_record_payment'),
                        textAlign: TextAlign.center,
                      ),
                    ),
                    if (collectable > 0) ...[
                      const SizedBox(height: 8),
                      AsyncButton(
                        label: l.t('bill_mark_paid'),
                        icon: Icons.task_alt_rounded,
                        style: AsyncButtonStyle.outlined,
                        foregroundColor: AppColors.success,
                        expand: true,
                        onPressed: () => _markPaid(customer, collectable),
                      ),
                    ],
                    const SizedBox(height: 12),
                    SectionCard(
                      title: l.t('bill_share_section'),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          AsyncButton(
                            label: l.t('wa_open'),
                            icon: Icons.chat_rounded,
                            color: AppColors.whatsapp,
                            expand: true,
                            onPressed: () => _openWhatsApp(bill),
                          ),
                          const SizedBox(height: 8),
                          AsyncButton(
                            label: l.t('wa_copy'),
                            icon: Icons.copy_rounded,
                            style: AsyncButtonStyle.outlined,
                            expand: true,
                            onPressed: () => _copy(bill),
                          ),
                          const SizedBox(height: 8),
                          AsyncButton(
                            label: l.t('pdf_preview'),
                            icon: Icons.visibility_outlined,
                            style: AsyncButtonStyle.outlined,
                            expand: true,
                            onPressed: () async {
                              final pdf = await _makePdf(bill);
                              if (!context.mounted) return;
                              await Navigator.of(context).push(
                                MaterialPageRoute(
                                  builder: (_) =>
                                      BillPdfPreviewScreen(pdf: pdf),
                                ),
                              );
                            },
                          ),
                          const SizedBox(height: 8),
                          AsyncButton(
                            label: l.t('pdf_download'),
                            icon: Icons.download_rounded,
                            style: AsyncButtonStyle.outlined,
                            expand: true,
                            onPressed: () async {
                              final pdf = await _makePdf(bill);
                              if (context.mounted) {
                                await BillPdf.download(context, pdf);
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          AsyncButton(
                            label: l.t('pdf_share'),
                            icon: Icons.share_rounded,
                            style: AsyncButtonStyle.outlined,
                            expand: true,
                            onPressed: () async {
                              final pdf = await _makePdf(bill);
                              if (context.mounted) {
                                await BillPdf.share(context, pdf);
                              }
                            },
                          ),
                          const SizedBox(height: 8),
                          AsyncButton(
                            label: l.t('pdf_print'),
                            icon: Icons.print_rounded,
                            style: AsyncButtonStyle.outlined,
                            expand: true,
                            onPressed: () async {
                              final pdf = await _makePdf(bill);
                              if (context.mounted) {
                                await BillPdf.printPdf(context, pdf);
                              }
                            },
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: l.t('bill_daily'),
                      child: lines.isEmpty
                          ? Text(
                              l.t('bill_no_milk'),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            )
                          : Column(
                              children: [
                                for (final line in lines)
                                  InfoRow(
                                    label:
                                        '${l.dayMonth(Dates.parse(line.dateKey))}'
                                        '${twoShifts ? ' (${l.t(line.shift.l10nKey)})' : ''}\n'
                                        '${qtyText(l, line.ml)} × ${Money.format(line.ratePaise)}',
                                    value: Money.format(line.amountPaise),
                                  ),
                              ],
                            ),
                    ),
                    const SizedBox(height: 12),
                    SectionCard(
                      title: l.t('bill_payments'),
                      child: payments.isEmpty
                          ? Text(
                              l.t('bill_no_payments'),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            )
                          : Column(
                              children: [
                                for (final p in payments)
                                  ListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                      Money.format(p.amountPaise),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    subtitle: Text(
                                      [
                                        l.dateKey(p.dateKey),
                                        l.t(p.method.l10nKey),
                                        if (p.note.isNotEmpty) p.note,
                                      ].join(' • '),
                                    ),
                                    trailing: const Icon(
                                      Icons.edit_outlined,
                                      size: 20,
                                    ),
                                    onTap: () => showPaymentSheet(
                                      context,
                                      customer: customer,
                                      billMonth: widget.month,
                                      existing: p,
                                    ),
                                  ),
                              ],
                            ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _PhoneDialog extends StatefulWidget {
  const _PhoneDialog({required this.initial});

  final String initial;

  @override
  State<_PhoneDialog> createState() => _PhoneDialogState();
}

class _PhoneDialogState extends State<_PhoneDialog> {
  final _formKey = GlobalKey<FormState>();
  late final _phone = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _phone.dispose();
    super.dispose();
  }

  void _ok() {
    if (_formKey.currentState!.validate()) Navigator.pop(context, _phone.text);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.t('wa_need_number_title')),
      content: SingleChildScrollView(
        child: Form(
          key: _formKey,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(l.t('wa_need_number_msg')),
              const SizedBox(height: 14),
              TextFormField(
                controller: _phone,
                autofocus: true,
                keyboardType: TextInputType.phone,
                onFieldSubmitted: (_) => _ok(),
                decoration: InputDecoration(
                  labelText: l.t('mobile'),
                  prefixText: '+91 ',
                ),
                validator: (v) =>
                    Phone.isValidIndian(v) ? null : l.t('v_phone'),
              ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.t('cancel')),
        ),
        FilledButton(onPressed: _ok, child: Text(l.t('wa_save_open'))),
      ],
    );
  }
}
