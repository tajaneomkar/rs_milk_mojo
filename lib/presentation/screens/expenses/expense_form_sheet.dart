import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/errors/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/cow.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/expense.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../../widgets/feedback.dart';
import 'expense_ui.dart';

/// Add or edit an expense. Returns true when something was saved or deleted.
Future<bool> showExpenseForm(
  BuildContext context, {
  required ExpenseKind kind,
  Expense? existing,
  String? cowId,
}) async {
  final cubit = context.read<FarmCubit>();
  final result = await showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: BoxConstraints(
      maxHeight: MediaQuery.sizeOf(context).height * 0.92,
      maxWidth: 640,
    ),
    builder: (_) => BlocProvider.value(
      value: cubit,
      child: _ExpenseForm(kind: kind, existing: existing, cowId: cowId),
    ),
  );
  if (result != null && context.mounted) {
    showSuccess(
      context,
      context.tr(result == 'deleted' ? 'deleted' : 'exp_saved'),
    );
  }
  return result != null;
}

class _ExpenseForm extends StatefulWidget {
  const _ExpenseForm({required this.kind, this.existing, this.cowId});

  final ExpenseKind kind;
  final Expense? existing;
  final String? cowId;

  @override
  State<_ExpenseForm> createState() => _ExpenseFormState();
}

class _ExpenseFormState extends State<_ExpenseForm> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _amount;
  late final TextEditingController _note;
  late ExpenseCategory _category;
  late DateTime _date;
  String? _cowId;

  bool get _isDairy => widget.kind == ExpenseKind.dairy;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _amount = TextEditingController(
      text: e == null ? '' : Money.toInput(e.amountPaise),
    );
    _note = TextEditingController(text: e?.note ?? '');
    _date = e?.date ?? Dates.today();
    _cowId = _isDairy ? (e?.cowId ?? widget.cowId) : null;
    final cats = _categories;
    _category = e?.category ?? cats.first;
  }

  @override
  void dispose() {
    _amount.dispose();
    _note.dispose();
    super.dispose();
  }

  List<ExpenseCategory> get _categories {
    final list = widget.cowId != null
        ? ExpenseCategory.forCow
        : ExpenseCategory.forKind(widget.kind);
    final current = widget.existing?.category;
    if (current != null && !list.contains(current)) return [...list, current];
    return list;
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amount = Money.parseRupees(_amount.text);
    if (amount == null || amount <= 0) {
      throw const AppException('err_amount_invalid');
    }
    final cubit = context.read<FarmCubit>();
    final e = widget.existing;
    final expense = e == null
        ? Expense(
            id: FarmCubit.newId(),
            kind: widget.kind,
            category: _category,
            amountPaise: amount,
            dateKey: Dates.key(_date),
            cowId: _cowId,
            note: _note.text.trim(),
            createdAt: DateTime.now(),
          )
        : e.copyWith(
            category: _category,
            amountPaise: amount,
            dateKey: Dates.key(_date),
            cowId: _cowId,
            clearCow: _cowId == null,
            note: _note.text.trim(),
          );
    await cubit.saveExpense(expense, previous: e);
    if (mounted) Navigator.pop(context, 'saved');
  }

  Future<void> _delete() async {
    final ok = await confirmAction(
      context,
      title: context.tr('exp_delete_title'),
      message: context.tr('confirm_delete_msg'),
      confirmLabel: context.tr('delete'),
      destructive: true,
    );
    if (!ok || !mounted) return;
    await context.read<FarmCubit>().deleteExpense(widget.existing!);
    if (mounted) Navigator.pop(context, 'deleted');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final cows = _isDairy ? context.read<FarmCubit>().cows : const <Cow>[];
    final cowItems = cows.where((c) => c.active || c.id == _cowId).toList();
    final inset = MediaQuery.viewInsetsOf(context).bottom;

    return Padding(
      padding: EdgeInsets.only(bottom: inset),
      child: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                l.t(widget.existing == null ? 'exp_add' : 'exp_edit'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 4),
              Text(
                l.t(_isDairy ? 'exp_dairy_title' : 'exp_home_title'),
                style: const TextStyle(color: AppColors.textSecondary),
              ),
              const SizedBox(height: 16),
              Text(
                l.t('exp_category'),
                style: Theme.of(context).textTheme.titleSmall,
              ),
              const SizedBox(height: 8),
              ChoiceChips<ExpenseCategory>(
                values: _categories,
                selected: _category,
                labelOf: (c) => l.t(c.l10nKey),
                iconOf: expenseIcon,
                onSelected: (c) => setState(() => _category = c),
              ),
              const SizedBox(height: 16),
              TextFormField(
                controller: _amount,
                autofocus: widget.existing == null,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[0-9.,]')),
                ],
                textInputAction: TextInputAction.next,
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                ),
                decoration: InputDecoration(
                  labelText: l.t('exp_amount'),
                  prefixIcon: const Icon(Icons.currency_rupee_rounded),
                ),
                validator: (v) {
                  final p = Money.parseRupees(v ?? '');
                  return (p == null || p <= 0) ? l.t('v_amount') : null;
                },
              ),
              const SizedBox(height: 14),
              DateField(
                label: l.t('date'),
                value: _date,
                onChanged: (d) => setState(() => _date = d),
              ),
              if (_isDairy && cowItems.isNotEmpty) ...[
                const SizedBox(height: 14),
                DropdownButtonFormField<String?>(
                  initialValue: _cowId,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: '${l.t('exp_cow')} (${l.t('optional')})',
                    prefixIcon: const Icon(Icons.pets_rounded),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(
                        l.t('exp_no_cow'),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    for (final c in cowItems)
                      DropdownMenuItem<String?>(
                        value: c.id,
                        child: Text(c.name, overflow: TextOverflow.ellipsis),
                      ),
                  ],
                  onChanged: (v) => setState(() => _cowId = v),
                ),
              ],
              const SizedBox(height: 14),
              TextFormField(
                controller: _note,
                maxLines: 2,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                decoration: InputDecoration(
                  labelText: '${l.t('exp_note')} (${l.t('optional')})',
                  prefixIcon: const Icon(Icons.notes_rounded),
                ),
              ),
              const SizedBox(height: 20),
              AsyncButton(
                label: l.t('save'),
                icon: Icons.check_rounded,
                expand: true,
                onPressed: _save,
              ),
              if (widget.existing != null) ...[
                const SizedBox(height: 8),
                AsyncButton(
                  label: l.t('delete'),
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
