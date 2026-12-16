import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/farm.dart';
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import 'language_picker.dart';

/// Farm details form used for first setup and in Settings.
class FarmForm extends StatefulWidget {
  const FarmForm({
    super.key,
    required this.initial,
    required this.submitLabel,
    required this.submitIcon,
    required this.onSubmit,
    this.showRateNote = false,
    this.applyLanguageImmediately = false,
  });

  final Farm initial;
  final String submitLabel;
  final IconData submitIcon;
  final Future<void> Function(Farm farm) onSubmit;
  final bool showRateNote;

  /// In setup the language changes the screen right away so the farmer can
  /// read the rest of the form in their language.
  final bool applyLanguageImmediately;

  @override
  State<FarmForm> createState() => _FarmFormState();
}

class _FarmFormState extends State<FarmForm> {
  final _formKey = GlobalKey<FormState>();
  late final _farmer = TextEditingController(text: widget.initial.farmerName);
  late final _dairy = TextEditingController(text: widget.initial.dairyName);
  late final _phone = TextEditingController(text: widget.initial.phone);
  late final _rate = TextEditingController(
    text: widget.initial.ratePaise > 0
        ? Money.toInput(widget.initial.ratePaise)
        : '',
  );
  late ShiftChoice _shift = widget.initial.shift;
  late String _language = widget.initial.language;

  @override
  void dispose() {
    _farmer.dispose();
    _dairy.dispose();
    _phone.dispose();
    _rate.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    await widget.onSubmit(
      widget.initial.copyWith(
        farmerName: _farmer.text.trim(),
        dairyName: _dairy.text.trim(),
        phone: _phone.text.trim().isEmpty ? '' : Phone.tenDigits(_phone.text),
        ratePaise: Money.parseRupees(_rate.text),
        shift: _shift,
        language: _language,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    const gap = SizedBox(height: 14);
    return Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SectionCard(
            title: l.t('settings_profile'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _farmer,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l.t('farmer_name'),
                    prefixIcon: const Icon(Icons.person_outline_rounded),
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? l.t('v_required') : null,
                ),
                gap,
                TextFormField(
                  controller: _dairy,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l.t('dairy_name'),
                    prefixIcon: const Icon(Icons.storefront_outlined),
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? l.t('v_required') : null,
                ),
                gap,
                TextFormField(
                  controller: _phone,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9+ ]')),
                    LengthLimitingTextInputFormatter(15),
                  ],
                  decoration: InputDecoration(
                    labelText: l.t('mobile'),
                    prefixIcon: const Icon(Icons.phone_outlined),
                    prefixText: '+91 ',
                  ),
                  validator: (v) {
                    final s = (v ?? '').trim();
                    if (s.isEmpty) return null;
                    return Phone.isValidIndian(s) ? null : l.t('v_phone');
                  },
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: l.t('settings_milk'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                TextFormField(
                  controller: _rate,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  inputFormatters: [
                    FilteringTextInputFormatter.allow(RegExp(r'[0-9.]')),
                  ],
                  decoration: InputDecoration(
                    labelText: l.t('default_rate'),
                    prefixIcon: const Icon(Icons.currency_rupee_rounded),
                    suffixText: l.t('per_litre'),
                    helperText: widget.showRateNote
                        ? l.t('settings_rate_note')
                        : null,
                    helperMaxLines: 4,
                  ),
                  validator: (v) {
                    final p = Money.parseRupees(v ?? '');
                    return (p == null || p <= 0 || p > 100000)
                        ? l.t('v_rate')
                        : null;
                  },
                ),
                const SizedBox(height: 18),
                Text(
                  l.t('preferred_shift'),
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 8),
                ChoiceChips<ShiftChoice>(
                  values: ShiftChoice.values,
                  selected: _shift,
                  labelOf: (s) => l.t(s.l10nKey),
                  iconOf: (s) => switch (s) {
                    ShiftChoice.morning => Icons.wb_sunny_outlined,
                    ShiftChoice.evening => Icons.nights_stay_outlined,
                    ShiftChoice.both => Icons.brightness_6_outlined,
                  },
                  onSelected: (s) => setState(() => _shift = s),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          SectionCard(
            title: l.t('language'),
            child: LanguagePicker(
              value: _language,
              onChanged: (code) {
                setState(() => _language = code);
                if (widget.applyLanguageImmediately) {
                  // Re-renders the form in the chosen language.
                  LanguagePicker.apply(context, code);
                }
              },
            ),
          ),
          const SizedBox(height: 22),
          AsyncButton(
            label: widget.submitLabel,
            icon: widget.submitIcon,
            expand: true,
            onPressed: _submit,
          ),
        ],
      ),
    );
  }
}
