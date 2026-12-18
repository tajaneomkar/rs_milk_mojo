import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../../widgets/feedback.dart';

/// Add or edit a customer. Pops with the saved [Customer].
class CustomerFormScreen extends StatefulWidget {
  const CustomerFormScreen({super.key, this.customer});

  final Customer? customer;

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen> {
  static const _quickQty = [250, 500, 750, 1000, 1500, 2000];

  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _phone;
  late final TextEditingController _customQty;
  late final TextEditingController _rate;
  late final TextEditingController _address;
  late final TextEditingController _opening;

  late int _qtyMl;
  late bool _custom;
  late ShiftChoice _shift;
  late DateTime _start;

  bool get _isEdit => widget.customer != null;

  @override
  void initState() {
    super.initState();
    final farm = context.read<FarmCubit>().farm;
    final c = widget.customer;
    _name = TextEditingController(text: c?.name ?? '');
    _phone = TextEditingController(text: c?.phone ?? '');
    _qtyMl = c?.quantityMl ?? 1000;
    _custom = !_quickQty.contains(_qtyMl);
    _customQty = TextEditingController(
      text: _custom ? Money.litresInput(_qtyMl) : '',
    );
    _rate = TextEditingController(
      text: Money.toInput(c?.ratePaise ?? farm.ratePaise),
    );
    _shift = c?.shift ?? farm.shift;
    _start = c?.startDate ?? Dates.today();
    _address = TextEditingController(text: c?.address ?? '');
    final opening = c?.openingBalancePaise ?? 0;
    _opening = TextEditingController(
      text: opening == 0 ? '' : Money.toInput(opening),
    );
  }

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _customQty.dispose();
    _rate.dispose();
    _address.dispose();
    _opening.dispose();
    super.dispose();
  }

  String _qtyLabel(int ml) => Money.litres(ml);

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final cubit = context.read<FarmCubit>();
    final qty = _custom ? Money.parseLitres(_customQty.text)! : _qtyMl;
    final rate = Money.parseRupees(_rate.text)!;
    final opening = _opening.text.trim().isEmpty
        ? 0
        : Money.parseRupees(_opening.text)!;
    final phone = _phone.text.trim().isEmpty
        ? ''
        : Phone.tenDigits(_phone.text);
    final old = widget.customer;
    final customer = old == null
        ? Customer(
            id: FarmCubit.newId(),
            name: _name.text.trim(),
            phone: phone,
            quantityMl: qty,
            ratePaise: rate,
            shift: _shift,
            startDate: _start,
            address: _address.text.trim(),
            openingBalancePaise: opening,
            createdAt: DateTime.now(),
          )
        : old.copyWith(
            name: _name.text.trim(),
            phone: phone,
            quantityMl: qty,
            ratePaise: rate,
            shift: _shift,
            startDate: _start,
            address: _address.text.trim(),
            openingBalancePaise: opening,
          );
    final saved = await cubit.saveCustomer(customer);
    if (!mounted) return;
    showSuccess(context, context.tr(_isEdit ? 'cust_updated' : 'cust_added'));
    Navigator.of(context).pop(saved);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t(_isEdit ? 'cust_edit_title' : 'cust_add')),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: pagePadding(context, bottom: 32 + bottomInset),
            child: PageBody(
              maxWidth: 640,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextFormField(
                    controller: _name,
                    textCapitalization: TextCapitalization.words,
                    textInputAction: TextInputAction.next,
                    maxLength: 80,
                    decoration: InputDecoration(
                      labelText: l.t('cust_name'),
                      prefixIcon: const Icon(Icons.person_outline_rounded),
                      counterText: '',
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? l.t('v_required')
                        : null,
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _phone,
                    keyboardType: TextInputType.phone,
                    textInputAction: TextInputAction.next,
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                      LengthLimitingTextInputFormatter(15),
                    ],
                    decoration: InputDecoration(
                      labelText: '${l.t('mobile')} (${l.t('optional')})',
                      helperText: l.t('cust_mobile_hint'),
                      prefixIcon: const Icon(Icons.phone_android_rounded),
                    ),
                    validator: (v) {
                      if (v == null || v.trim().isEmpty) return null;
                      return Phone.isValidIndian(v) ? null : l.t('v_phone');
                    },
                  ),
                  const SizedBox(height: 20),
                  _Label(
                    l.t(
                      _shift == ShiftChoice.both ? 'cust_qty_each' : 'cust_qty',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      for (final q in _quickQty)
                        ChoiceChip(
                          label: Text(_qtyLabel(q)),
                          selected: !_custom && _qtyMl == q,
                          onSelected: (_) => setState(() {
                            _custom = false;
                            _qtyMl = q;
                          }),
                        ),
                      ChoiceChip(
                        label: Text(l.t('cust_custom')),
                        avatar: const Icon(Icons.edit_outlined, size: 18),
                        selected: _custom,
                        onSelected: (_) => setState(() {
                          _custom = true;
                          if (_customQty.text.isEmpty) {
                            _customQty.text = Money.litresInput(_qtyMl);
                          }
                        }),
                      ),
                    ],
                  ),
                  if (_custom) ...[
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _customQty,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: l.t('cust_custom_litres'),
                        suffixText: l.t('litre_short'),
                      ),
                      validator: (v) {
                        final ml = Money.parseLitres(v ?? '');
                        return (ml == null || ml <= 0 || ml > 50000)
                            ? l.t('v_qty')
                            : null;
                      },
                    ),
                  ],
                  const SizedBox(height: 20),
                  TextFormField(
                    controller: _rate,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: l.t('cust_rate'),
                      prefixText: '₹ ',
                      helperText: _isEdit ? l.t('cust_rate_note') : null,
                      helperMaxLines: 3,
                    ),
                    validator: (v) {
                      final p = Money.parseRupees(v ?? '');
                      return (p == null || p <= 0 || p > 100000)
                          ? l.t('v_rate')
                          : null;
                    },
                  ),
                  const SizedBox(height: 20),
                  _Label(l.t('cust_shift')),
                  const SizedBox(height: 8),
                  ChoiceChips<ShiftChoice>(
                    values: ShiftChoice.values,
                    selected: _shift,
                    labelOf: (s) => l.t(s.l10nKey),
                    iconOf: (s) => switch (s) {
                      ShiftChoice.morning => Icons.wb_sunny_outlined,
                      ShiftChoice.evening => Icons.nights_stay_outlined,
                      ShiftChoice.both => Icons.sync_rounded,
                    },
                    onSelected: (s) => setState(() => _shift = s),
                  ),
                  const SizedBox(height: 20),
                  DateField(
                    label: l.t('cust_start'),
                    value: _start,
                    helper: l.t('cust_start_help'),
                    onChanged: (d) => setState(() => _start = d),
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _address,
                    maxLines: 2,
                    minLines: 1,
                    maxLength: 200,
                    decoration: InputDecoration(
                      labelText: '${l.t('cust_address')} (${l.t('optional')})',
                      prefixIcon: const Icon(Icons.home_outlined),
                      counterText: '',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Theme(
                    data: Theme.of(
                      context,
                    ).copyWith(dividerColor: AppColors.transparent),
                    child: ExpansionTile(
                      tilePadding: EdgeInsets.zero,
                      initiallyExpanded:
                          (widget.customer?.openingBalancePaise ?? 0) > 0,
                      title: Text(
                        l.t('more_options'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      leading: const Icon(
                        Icons.tune_rounded,
                        color: AppColors.primaryDark,
                      ),
                      childrenPadding: const EdgeInsets.only(bottom: 8),
                      children: [
                        TextFormField(
                          controller: _opening,
                          keyboardType: const TextInputType.numberWithOptions(
                            decimal: true,
                          ),
                          decoration: InputDecoration(
                            labelText: l.t('cust_opening'),
                            prefixText: '₹ ',
                            hintText: '0',
                            helperText: l.t('cust_opening_help'),
                            helperMaxLines: 4,
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) return null;
                            final p = Money.parseRupees(v);
                            return p == null ? l.t('v_amount') : null;
                          },
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  AsyncButton(
                    label: l.t('cust_save'),
                    icon: Icons.check_rounded,
                    expand: true,
                    onPressed: _save,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Label extends StatelessWidget {
  const _Label(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
  );
}
