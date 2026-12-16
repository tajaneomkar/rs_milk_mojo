import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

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
import '../../widgets/month_selector.dart';
import '../bills/bill_detail_screen.dart';
import '../bills/payment_sheet.dart';
import 'customer_form_screen.dart';

enum _Section { milk, payments, bills }

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({super.key, required this.customerId});

  final String customerId;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen> {
  Month _month = Month.current();
  _Section _section = _Section.milk;
  bool _loading = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    final c = context.read<FarmCubit>().customer(widget.customerId);
    if (c != null && c.startMonth.isAfter(_month)) _month = c.startMonth;
    _load();
  }

  Future<void> _load() async {
    final cubit = context.read<FarmCubit>();
    final month = _month;
    final needMilk = !cubit.isMilkMonthLoaded(month);
    final needPay = cubit.payments(month) == null;
    if (!needMilk && !needPay) {
      setState(() => _error = null);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Future.wait([
        if (needMilk) cubit.loadMilkMonth(month),
        if (needPay) cubit.loadPayments(month),
      ]);
    } catch (e) {
      if (mounted && month == _month) setState(() => _error = e);
    } finally {
      if (mounted && month == _month) setState(() => _loading = false);
    }
  }

  void _setMonth(Month m) {
    setState(() => _month = m);
    _load();
  }

  void _openBill(Month m) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            BillDetailScreen(customerId: widget.customerId, month: m),
      ),
    );
  }

  Future<void> _edit(Customer c) async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => CustomerFormScreen(customer: c)));
  }

  Future<void> _toggleActive(Customer c) async {
    final l = context.l10n;
    final stopping = c.active;
    final ok = await confirmAction(
      context,
      title: l.t(stopping ? 'cust_stop' : 'cust_restart'),
      message: l.t(stopping ? 'cust_stop_confirm' : 'cust_restart_confirm'),
      confirmLabel: l.t(stopping ? 'cust_stop' : 'cust_restart'),
      destructive: stopping,
    );
    if (!ok || !mounted) return;
    await context.read<FarmCubit>().setCustomerActive(c, !stopping);
    if (mounted) {
      showSuccess(
        context,
        context.tr(stopping ? 'cust_stopped_msg' : 'cust_restarted_msg'),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return BlocBuilder<FarmCubit, FarmState>(
      builder: (context, _) {
        final cubit = context.read<FarmCubit>();
        final c = cubit.customer(widget.customerId);
        if (c == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyState(
              icon: Icons.person_off_outlined,
              title: l.t('cust_not_found'),
            ),
          );
        }
        final bill = cubit.bill(c, _month);
        return Scaffold(
          appBar: AppBar(
            title: Text(c.name, maxLines: 1, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: l.t('edit'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => _edit(c),
              ),
            ],
          ),
          body: SafeArea(
            child: ListView(
              padding: pagePadding(context, top: 4, bottom: 32),
              children: [
                PageBody(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _Header(customer: c),
                      const SizedBox(height: 12),
                      MonthSelector(
                        month: _month,
                        min: c.startMonth,
                        onChanged: _setMonth,
                      ),
                      const SizedBox(height: 12),
                      if (bill != null) _BillCard(bill: bill),
                      const SizedBox(height: 12),
                      _actions(c),
                      const SizedBox(height: 16),
                      SegmentedButton<_Section>(
                        showSelectedIcon: false,
                        segments: [
                          ButtonSegment(
                            value: _Section.milk,
                            label: _segLabel(l.t('cust_tab_milk')),
                          ),
                          ButtonSegment(
                            value: _Section.payments,
                            label: _segLabel(l.t('cust_tab_payments')),
                          ),
                          ButtonSegment(
                            value: _Section.bills,
                            label: _segLabel(l.t('cust_tab_bills')),
                          ),
                        ],
                        selected: {_section},
                        onSelectionChanged: (s) =>
                            setState(() => _section = s.first),
                      ),
                      const SizedBox(height: 12),
                      _sectionBody(c),
                      const SizedBox(height: 24),
                      AsyncButton(
                        label: l.t(c.active ? 'cust_stop' : 'cust_restart'),
                        icon: c.active
                            ? Icons.pause_circle_outline_rounded
                            : Icons.play_circle_outline_rounded,
                        style: AsyncButtonStyle.outlined,
                        foregroundColor: c.active
                            ? AppColors.error
                            : AppColors.primaryDark,
                        expand: true,
                        onPressed: () => _toggleActive(c),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _segLabel(String s) =>
      Text(s, maxLines: 1, overflow: TextOverflow.ellipsis);

  Widget _actions(Customer c) {
    final l = context.l10n;
    final pay = FilledButton.icon(
      onPressed: () =>
          showPaymentSheet(context, customer: c, billMonth: _month),
      icon: const Icon(Icons.payments_outlined),
      label: Text(l.t('cust_record_payment'), textAlign: TextAlign.center),
    );
    final share = OutlinedButton.icon(
      onPressed: () => _openBill(_month),
      icon: const Icon(Icons.receipt_long_outlined),
      label: Text(l.t('cust_view_bill'), textAlign: TextAlign.center),
    );
    return LayoutBuilder(
      builder: (context, box) {
        if (box.maxWidth < 420) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [pay, const SizedBox(height: 8), share],
          );
        }
        return Row(
          children: [
            Expanded(child: pay),
            const SizedBox(width: 10),
            Expanded(child: share),
          ],
        );
      },
    );
  }

  Widget _sectionBody(Customer c) {
    final l = context.l10n;
    if (_section != _Section.bills) {
      if (_error != null) {
        return ErrorView(
          message: errorMessage(context, _error!),
          onRetry: _load,
        );
      }
      if (_loading) {
        return const Padding(padding: EdgeInsets.all(24), child: LoadingView());
      }
    }
    final cubit = context.read<FarmCubit>();
    switch (_section) {
      case _Section.milk:
        final lines = Billing.linesFor(c.id, cubit.milkDays(_month));
        if (lines.isEmpty) return _Empty(l.t('cust_no_milk_month'));
        return Card(
          child: Column(
            children: [
              for (var i = 0; i < lines.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _MilkLineTile(line: lines[i]),
              ],
            ],
          ),
        );
      case _Section.payments:
        final pays = cubit.payments(_month) ?? const <Payment>[];
        final mine = pays.where((p) => p.customerId == c.id).toList();
        if (mine.isEmpty) return _Empty(l.t('cust_no_payments_month'));
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Column(
                children: [
                  for (var i = 0; i < mine.length; i++) ...[
                    if (i > 0) const Divider(height: 1),
                    ListTile(
                      leading: const Icon(
                        Icons.payments_outlined,
                        color: AppColors.success,
                      ),
                      title: Text(
                        Money.format(mine[i].amountPaise),
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text(
                        [
                          l.dateKey(mine[i].dateKey),
                          l.t(mine[i].method.l10nKey),
                          if (mine[i].note.isNotEmpty) mine[i].note,
                        ].join(' • '),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      trailing: const Icon(Icons.edit_outlined, size: 20),
                      onTap: () => showPaymentSheet(
                        context,
                        customer: c,
                        billMonth: Month.parse(mine[i].billMonth),
                        existing: mine[i],
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 6),
            Text(
              l.t('cust_tap_to_correct'),
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12.5,
              ),
            ),
          ],
        );
      case _Section.bills:
        final months = <Month>[];
        for (
          var m = Month.current();
          !m.isBefore(c.startMonth);
          m = m.previous
        ) {
          months.add(m);
          if (months.length >= 60) break;
        }
        return Card(
          child: Column(
            children: [
              for (var i = 0; i < months.length; i++) ...[
                if (i > 0) const Divider(height: 1),
                _BillMonthTile(
                  bill: cubit.bill(c, months[i]),
                  month: months[i],
                  onTap: () => _openBill(months[i]),
                ),
              ],
            ],
          ),
        );
    }
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.customer});

  final Customer customer;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = customer;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InitialAvatar(name: c.name, size: 52, inactive: !c.active),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    c.name,
                    style: const TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    l.t('cust_since', {'date': l.date(c.startDate)}),
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      TagChip(
                        label:
                            '${Money.litres(c.quantityMl)} • ${l.t(c.shift.l10nKey)}',
                        icon: Icons.water_drop_outlined,
                        color: AppColors.primaryLight,
                        textColor: AppColors.primaryDark,
                      ),
                      TagChip(
                        label:
                            '${Money.format(c.ratePaise)}${l.t('per_litre')}',
                        icon: Icons.currency_rupee_rounded,
                      ),
                      if (!c.active)
                        TagChip(
                          label: l.t('cust_stopped'),
                          icon: Icons.pause_circle_outline_rounded,
                          color: AppColors.errorBg,
                          textColor: AppColors.error,
                        ),
                    ],
                  ),
                  if (c.phone.isNotEmpty || c.address.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    if (c.phone.isNotEmpty)
                      _IconLine(
                        icon: Icons.phone_android_rounded,
                        text: c.phone,
                      ),
                    if (c.address.isNotEmpty)
                      _IconLine(icon: Icons.home_outlined, text: c.address),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 2),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 6),
        Expanded(child: Text(text, style: const TextStyle(fontSize: 14))),
      ],
    ),
  );
}

class _BillCard extends StatelessWidget {
  const _BillCard({required this.bill});

  final CustomerBill bill;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final b = bill;
    return SectionCard(
      title: l.monthYear(b.month),
      trailing: StatusChip(status: b.status, dense: true),
      child: Column(
        children: [
          InfoRow(label: l.t('cust_total_milk'), value: Money.litres(b.milkMl)),
          InfoRow(
            label: l.t('cust_milk_amount'),
            value: Money.format(b.milkPaise),
          ),
          InfoRow(
            label: l.t('cust_previous'),
            value: Money.format(b.previousPaise),
          ),
          const Divider(),
          InfoRow(
            label: l.t('cust_payable'),
            value: Money.format(b.payablePaise),
            bold: true,
          ),
          InfoRow(
            label: l.t('cust_paid'),
            value: Money.format(b.paidPaise),
            valueColor: b.paidPaise > 0 ? AppColors.success : null,
          ),
          const Divider(),
          if (b.remainingPaise >= 0)
            InfoRow(
              label: l.t('cust_remaining'),
              value: Money.format(b.remainingPaise),
              bold: true,
              big: true,
              valueColor: b.remainingPaise > 0
                  ? AppColors.error
                  : AppColors.success,
            )
          else
            InfoRow(
              label: l.t('cust_advance_held'),
              value: Money.format(b.advancePaise),
              bold: true,
              big: true,
              valueColor: AppColors.success,
            ),
        ],
      ),
    );
  }
}

class _MilkLineTile extends StatelessWidget {
  const _MilkLineTile({required this.line});

  final BillLine line;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Icon(
            line.shift == Shift.morning
                ? Icons.wb_sunny_outlined
                : Icons.nights_stay_outlined,
            size: 18,
            color: AppColors.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              '${l.dayMonth(Dates.parse(line.dateKey))} • ${l.t(line.shift.l10nKey)}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            Money.litres(line.ml),
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
          const SizedBox(width: 12),
          SizedBox(
            width: 76,
            child: Text(
              Money.format(line.amountPaise),
              textAlign: TextAlign.end,
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }
}

class _BillMonthTile extends StatelessWidget {
  const _BillMonthTile({
    required this.bill,
    required this.month,
    required this.onTap,
  });

  final CustomerBill? bill;
  final Month month;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final b = bill;
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.monthYear(month),
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  if (b != null)
                    Text(
                      '${Money.litres(b.milkMl)} • ${Money.format(b.milkPaise)}',
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13,
                      ),
                    ),
                ],
              ),
            ),
            if (b != null)
              Flexible(child: StatusChip(status: b.status, dense: true)),
            const Icon(
              Icons.chevron_right_rounded,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 24),
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: const TextStyle(color: AppColors.textSecondary),
    ),
  );
}
