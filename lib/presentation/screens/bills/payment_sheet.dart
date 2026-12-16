import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/payment.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../../widgets/feedback.dart';

/// Amount that can sensibly be collected against [month]: what that bill
/// still shows as due, but never more than the customer owes today (an older
/// bill may already have been settled by a payment in a later month).
int collectableFor(FarmCubit cubit, Customer customer, Month month) {
  final due = cubit.bill(customer, month)?.duePaise ?? 0;
  return math.min(due, math.max(0, cubit.balance(customer)));
}

/// Record a new payment, or correct/delete [existing]. Returns true when
/// something was saved or deleted.
Future<bool> showPaymentSheet(
  BuildContext context, {
  required Customer customer,
  required Month billMonth,
  Payment? existing,
}) async {
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      maxWidth: 640,
    ),
    builder: (_) => _PaymentForm(
      customer: customer,
      billMonth: billMonth,
      existing: existing,
    ),
  );
  if (result != null && context.mounted) {
    showSuccess(context, context.tr(result));
  }
  return result != null;
}

class _PaymentForm extends StatefulWidget {
  const _PaymentForm({
    required this.customer,
    required this.billMonth,
    this.existing,
  });

  final Customer customer;
  final Month billMonth;
  final Payment? existing;

  @override
  State<_PaymentForm> createState() => _PaymentFormState();
}

class _PaymentFormState extends State<_PaymentForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late DateTime _date;
  late PaymentMethod _method;
  late final int _due;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final cubit = context.read<FarmCubit>();
    // While correcting a payment, its own amount counts as still due.
    _due = e == null
        ? collectableFor(cubit, widget.customer, widget.billMonth)
        : math.max(0, cubit.balance(widget.customer) + e.amountPaise);
    _amount = TextEditingController(
      text: e != null
          ? Money.toInput(e.amountPaise)
          : (_due > 0 ? Money.toInput(_due) : ''),
    );
    _note = TextEditingController(text: e?.note ?? '');
    _date = e?.date ?? Dates.today();
    _method = e?.method ?? PaymentMethod.cash;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final amount = Money.parseRupees(_amount.text)!;
    final l = context.l10n;
    if (amount > _due) {
      final ok = await confirmAction(
        context,
        title: l.t('pay_x_over_title'),
        message: l.t('pay_x_over_msg', {
          'amount': Money.format(amount),
          'extra': Money.format(amount - _due),
        }),
        confirmLabel: l.t('confirm'),
      );
      if (!ok || !mounted) return;
    }
    final cubit = context.read<FarmCubit>();
    final e = widget.existing;
    if (e == null) {
      await cubit.addPayment(
        customer: widget.customer,
        billMonth: widget.billMonth,
        amountPaise: amount,
        date: _date,
        method: _method,
        note: _note.text,
      );
    } else {
      await cubit.updatePayment(
        e.copyWith(
          amountPaise: amount,
          dateKey: Dates.key(_date),
          method: _method,
          note: _note.text.trim(),
        ),
      );
    }
    if (mounted) {
      Navigator.pop(context, e == null ? 'pay_x_recorded' : 'pay_x_updated');
    }
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: context.tr('confirm_delete_title'),
      message: context.tr('confirm_delete_msg'),
      confirmLabel: context.tr('delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await context.read<FarmCubit>().deletePayment(widget.existing!);
    if (mounted) Navigator.pop(context, 'deleted');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final text = Theme.of(context).textTheme;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                l.t(
                  widget.existing == null
                      ? 'pay_x_title_new'
                      : 'pay_x_title_edit',
                ),
                style: text.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                '${widget.customer.name}\n${l.t('pay_x_for_bill', {'month': l.monthYear(widget.billMonth)})}',
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 8),
              Text(
                l.t('pay_x_balance', {'amount': Money.format(_due)}),
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _amount,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: l.t('pay_x_amount'),
                  prefixIcon: const Icon(Icons.currency_rupee_rounded),
                ),
                validator: (v) {
                  final p = Money.parseRupees(v ?? '');
                  return (p == null || p <= 0) ? l.t('v_amount') : null;
                },
              ),
              const SizedBox(height: 14),
              DateField(
                label: l.t('pay_x_date'),
                value: _date,
                first: widget.customer.startDate,
                onChanged: (d) => setState(() => _date = d),
              ),
              const SizedBox(height: 14),
              Text(l.t('pay_x_method'), style: text.titleSmall),
              const SizedBox(height: 8),
              ChoiceChips<PaymentMethod>(
                values: PaymentMethod.values,
                selected: _method,
                labelOf: (m) => l.t(m.l10nKey),
                onSelected: (m) => setState(() => _method = m),
              ),
              const SizedBox(height: 14),
              TextFormField(
                controller: _note,
                maxLength: 300,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: l.t('pay_x_note'),
                  counterText: '',
                  prefixIcon: const Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 20),
              AsyncButton(
                label: l.t('pay_x_save'),
                icon: Icons.check_rounded,
                expand: true,
                onPressed: _save,
              ),
              if (widget.existing != null) ...[
                const SizedBox(height: 8),
                AsyncButton(
                  label: l.t('pay_x_delete'),
                  icon: Icons.delete_outline_rounded,
                  style: AsyncButtonStyle.text,
                  expand: true,
                  onPressed: _delete,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
