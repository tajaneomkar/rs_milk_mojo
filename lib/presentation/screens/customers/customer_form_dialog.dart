import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../state/app_cubit.dart';

class CustomerFormDialog extends StatefulWidget {
  const CustomerFormDialog({super.key, this.existing});

  final Customer? existing;

  @override
  State<CustomerFormDialog> createState() => _CustomerFormDialogState();
}

class _CustomerFormDialogState extends State<CustomerFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _nameCtrl;
  late final TextEditingController _numberCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _whatsappCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _routeCtrl;
  late final TextEditingController _notesCtrl;
  late final TextEditingController _morningCtrl;
  late final TextEditingController _eveningCtrl;
  late final TextEditingController _priceCtrl;
  late final TextEditingController _dueDayCtrl;
  final _openingBalCtrl = TextEditingController();
  final _openingReasonCtrl = TextEditingController(text: 'Opening balance');
  DateTime _openingDate = DateTime.now();
  late DeliverySchedule _schedule;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final farm = context.read<AppCubit>().state.activeFarm!;
    final c = widget.existing;
    _nameCtrl = TextEditingController(text: c?.name ?? '');
    _numberCtrl = TextEditingController(text: c?.customerNumber ?? '');
    _phoneCtrl = TextEditingController(text: c?.phone ?? '');
    _whatsappCtrl = TextEditingController(text: c?.whatsappNumber ?? '');
    _addressCtrl = TextEditingController(text: c?.address ?? '');
    _routeCtrl = TextEditingController(text: c?.route ?? '');
    _notesCtrl = TextEditingController(text: c?.notes ?? '');
    _morningCtrl = TextEditingController(
      text: c != null ? DairyMath.mlToInputString(c.defaultMorningMl) : '1',
    );
    _eveningCtrl = TextEditingController(
      text: c != null ? DairyMath.mlToInputString(c.defaultEveningMl) : '1',
    );
    _priceCtrl = TextEditingController(
      text: DairyMath.paiseToInputString(
        c?.pricePerLitrePaise ?? farm.defaultPricePerLitrePaise,
      ),
    );
    _dueDayCtrl = TextEditingController(
      text: c?.billingDueDay?.toString() ?? '',
    );
    _schedule = c?.schedule ?? DeliverySchedule.both;
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _numberCtrl.dispose();
    _phoneCtrl.dispose();
    _whatsappCtrl.dispose();
    _addressCtrl.dispose();
    _routeCtrl.dispose();
    _notesCtrl.dispose();
    _morningCtrl.dispose();
    _eveningCtrl.dispose();
    _priceCtrl.dispose();
    _dueDayCtrl.dispose();
    _openingBalCtrl.dispose();
    _openingReasonCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final cubit = context.read<AppCubit>();
    final farm = cubit.state.activeFarm!;

    final pricePaise = DairyMath.parseRupeesToPaise(_priceCtrl.text);
    final amMl = _schedule == DeliverySchedule.evening
        ? 0
        : (DairyMath.parseLitresToMl(_morningCtrl.text) ?? 0);
    final pmMl = _schedule == DeliverySchedule.morning
        ? 0
        : (DairyMath.parseLitresToMl(_eveningCtrl.text) ?? 0);
    if (pricePaise == null || pricePaise <= 0) return;

    int? dueDay;
    if (_dueDayCtrl.text.trim().isNotEmpty) {
      dueDay = int.tryParse(_dueDayCtrl.text.trim())?.clamp(1, 28);
    }

    int? openingPaise;
    if (widget.existing == null && _openingBalCtrl.text.trim().isNotEmpty) {
      openingPaise = DairyMath.parseRupeesToPaise(_openingBalCtrl.text);
    }

    setState(() => _saving = true);
    final customer = Customer(
      id: widget.existing?.id ?? 'cust_${const Uuid().v4().substring(0, 8)}',
      farmId: farm.id,
      name: _nameCtrl.text.trim(),
      customerNumber: _numberCtrl.text.trim(),
      phone: _phoneCtrl.text.trim(),
      whatsappNumber: _whatsappCtrl.text.trim().isEmpty
          ? _phoneCtrl.text.trim()
          : _whatsappCtrl.text.trim(),
      address: _addressCtrl.text.trim(),
      route: _routeCtrl.text.trim(),
      notes: _notesCtrl.text.trim(),
      defaultMorningMl: amMl,
      defaultEveningMl: pmMl,
      schedule: _schedule,
      pricePerLitrePaise: pricePaise,
      billingDueDay: dueDay,
      creditBalancePaise: widget.existing?.creditBalancePaise ?? 0,
      archived: widget.existing?.archived ?? false,
      createdAt: widget.existing?.createdAt ?? DateTime.now(),
    );

    final ok = await cubit.saveCustomer(
      customer,
      openingBalancePaise: openingPaise,
      openingDate: _openingDate,
      openingReason: _openingReasonCtrl.text,
    );
    if (mounted) {
      setState(() => _saving = false);
      if (ok) Navigator.of(context).pop(customer);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEdit = widget.existing != null;
    final isOwner = context.read<AppCubit>().state.isOwner;

    return AlertDialog(
      title: Text(isEdit ? 'Edit Customer' : 'Add Customer'),
      content: SizedBox(
        width: 480,
        child: SingleChildScrollView(
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(labelText: 'Customer Name *'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'Required' : null,
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _numberCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Customer No. (optional)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _routeCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Route / Area',
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(labelText: 'Phone'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _whatsappCtrl,
                        keyboardType: TextInputType.phone,
                        decoration:
                            const InputDecoration(labelText: 'WhatsApp Number'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: _addressCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Delivery Address'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<DeliverySchedule>(
                  value: _schedule,
                  decoration:
                      const InputDecoration(labelText: 'Delivery Schedule'),
                  items: const [
                    DropdownMenuItem(
                      value: DeliverySchedule.both,
                      child: Text('Morning & Evening'),
                    ),
                    DropdownMenuItem(
                      value: DeliverySchedule.morning,
                      child: Text('Morning Only'),
                    ),
                    DropdownMenuItem(
                      value: DeliverySchedule.evening,
                      child: Text('Evening Only'),
                    ),
                  ],
                  onChanged: (v) =>
                      setState(() => _schedule = v ?? DeliverySchedule.both),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    if (_schedule != DeliverySchedule.evening)
                      Expanded(
                        child: TextFormField(
                          controller: _morningCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Default Morning (L)',
                          ),
                        ),
                      ),
                    if (_schedule == DeliverySchedule.both)
                      const SizedBox(width: 10),
                    if (_schedule != DeliverySchedule.morning)
                      Expanded(
                        child: TextFormField(
                          controller: _eveningCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Default Evening (L)',
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        decoration: const InputDecoration(
                          labelText: 'Price per Litre (₹) *',
                          prefixText: '₹ ',
                        ),
                        validator: (v) {
                          final p = DairyMath.parseRupeesToPaise(v ?? '');
                          return (p == null || p <= 0) ? 'Invalid price' : null;
                        },
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextFormField(
                        controller: _dueDayCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Due Day (1–28, optional)',
                        ),
                      ),
                    ),
                  ],
                ),
                if (!isEdit && isOwner) ...[
                  const Divider(height: 24),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Optional Opening Balance (recorded as ledger adjustment)',
                      style: Theme.of(context).textTheme.labelMedium,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _openingBalCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true, signed: true),
                          decoration: const InputDecoration(
                            labelText: 'Opening Balance (₹)',
                            prefixText: '₹ ',
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _openingReasonCtrl,
                          decoration: const InputDecoration(labelText: 'Reason'),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        'Effective Date: ${DairyMath.formatDateDisplay(_openingDate)}',
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () async {
                          final picked = await showDatePicker(
                            context: context,
                            initialDate: _openingDate,
                            firstDate: DateTime(2020),
                            lastDate: DateTime.now().add(const Duration(days: 30)),
                          );
                          if (picked != null) {
                            setState(() => _openingDate = picked);
                          }
                        },
                        child: const Text('Change'),
                      ),
                    ],
                  ),
                ],
                const SizedBox(height: 10),
                TextFormField(
                  controller: _notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
                  maxLines: 2,
                ),
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: _saving ? null : _submit,
          child: Text(_saving ? 'Saving...' : 'Save'),
        ),
      ],
    );
  }
}
