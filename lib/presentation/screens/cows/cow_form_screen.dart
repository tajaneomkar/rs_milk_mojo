import 'dart:ui' as ui;

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../config/firebase_options.dart';
import '../../../core/errors/app_exception.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/cow.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import '../../widgets/date_field.dart';
import '../../widgets/feedback.dart';
import 'cow_photo.dart';

/// Add or edit a cow. Pops with the saved [Cow].
class CowFormScreen extends StatefulWidget {
  const CowFormScreen({super.key, this.cow});

  final Cow? cow;

  @override
  State<CowFormScreen> createState() => _CowFormScreenState();
}

class _CowFormScreenState extends State<CowFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _breed;
  late final TextEditingController _amount;
  late final TextEditingController _notes;
  DateTime? _purchaseDate;
  Uint8List? _newPhoto;
  late bool _active;
  bool _picking = false;

  bool get _isEdit => widget.cow != null;

  @override
  void initState() {
    super.initState();
    final c = widget.cow;
    _name = TextEditingController(text: c?.name ?? '');
    _breed = TextEditingController(text: c?.breed ?? '');
    _amount = TextEditingController(
      text: c?.purchasePaise == null ? '' : Money.toInput(c!.purchasePaise!),
    );
    _notes = TextEditingController(text: c?.notes ?? '');
    _purchaseDate = c?.purchaseDate;
    _active = c?.active ?? true;
  }

  @override
  void dispose() {
    _name.dispose();
    _breed.dispose();
    _amount.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto() async {
    if (_picking) return;
    _picking = true;
    try {
      final result = await FilePicker.platform.pickFiles(
        type: FileType.image,
        withData: true,
      );
      final bytes = result?.files.single.bytes;
      if (bytes == null) return;
      final small = await _shrink(bytes);
      if (mounted) setState(() => _newPhoto = small);
    } catch (_) {
      if (mounted) showError(context, const AppException('err_photo_read'));
    } finally {
      _picking = false;
    }
  }

  /// Makes the photo small (480 px wide) so it loads fast and uses little space.
  static Future<Uint8List> _shrink(Uint8List bytes) async {
    final codec = await ui.instantiateImageCodec(bytes, targetWidth: 480);
    final frame = await codec.getNextFrame();
    final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
    frame.image.dispose();
    codec.dispose();
    if (data == null) throw const AppException('err_photo_read');
    return data.buffer.asUint8List();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final amountText = _amount.text.trim();
    final amount = amountText.isEmpty ? null : Money.parseRupees(amountText);
    if (amountText.isNotEmpty && amount == null) {
      throw const AppException('err_amount_invalid');
    }
    final cubit = context.read<FarmCubit>();
    final old = widget.cow;
    final cow = old == null
        ? Cow(
            id: FarmCubit.newId(),
            name: _name.text.trim(),
            breed: _breed.text.trim(),
            purchaseDate: _purchaseDate,
            purchasePaise: amount,
            notes: _notes.text.trim(),
            createdAt: DateTime.now(),
          )
        : old.copyWith(
            name: _name.text.trim(),
            breed: _breed.text.trim(),
            purchaseDate: _purchaseDate,
            clearPurchaseDate: _purchaseDate == null,
            purchasePaise: amount,
            clearPurchasePaise: amount == null,
            notes: _notes.text.trim(),
            active: _active,
          );
    final saved = await cubit.saveCow(cow, photo: _newPhoto);
    if (!mounted) return;
    showSuccess(context, context.tr('cow_saved'));
    Navigator.pop(context, saved);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: Dates.today(),
      firstDate: DateTime(2000),
      lastDate: Dates.today(),
    );
    if (picked != null && mounted) {
      setState(() => _purchaseDate = Dates.dateOnly(picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final opt = ' (${l.t('optional')})';
    final hasPhoto = _newPhoto != null || widget.cow?.photoRef != null;
    return Scaffold(
      appBar: AppBar(title: Text(l.t(_isEdit ? 'cow_edit' : 'cow_add'))),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: PageBody(
            maxWidth: 640,
            child: ListView(
              padding: pagePadding(context, top: 16, bottom: 32),
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              children: [
                Center(
                  child: Column(
                    children: [
                      CowPhoto(
                        photoRef: widget.cow?.photoRef,
                        bytes: _newPhoto,
                        size: 104,
                      ),
                      const SizedBox(height: 6),
                      if (DefaultFirebaseOptions.photosEnabled)
                        TextButton.icon(
                          onPressed: _pickPhoto,
                          icon: const Icon(Icons.photo_camera_outlined),
                          label: Text(
                            '${l.t(hasPhoto ? 'cow_change_photo' : 'cow_add_photo')}$opt',
                            textAlign: TextAlign.center,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _name,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: l.t('cow_name'),
                    hintText: l.t('cow_name_hint'),
                    prefixIcon: const Icon(Icons.pets_rounded),
                  ),
                  validator: (v) =>
                      (v ?? '').trim().isEmpty ? l.t('v_required') : null,
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _breed,
                  textCapitalization: TextCapitalization.words,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: '${l.t('cow_breed')}$opt',
                    hintText: l.t('cow_breed_hint'),
                    prefixIcon: const Icon(Icons.category_outlined),
                  ),
                ),
                const SizedBox(height: 14),
                if (_purchaseDate == null)
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.event_rounded),
                    label: Text('${l.t('cow_set_date')}$opt'),
                  )
                else
                  Row(
                    children: [
                      Expanded(
                        child: DateField(
                          label: l.t('cow_purchase_date'),
                          value: _purchaseDate!,
                          first: DateTime(2000),
                          onChanged: (d) => setState(() => _purchaseDate = d),
                        ),
                      ),
                      IconButton(
                        tooltip: l.t('cow_clear_date'),
                        onPressed: () => setState(() => _purchaseDate = null),
                        icon: const Icon(Icons.close_rounded),
                      ),
                    ],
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
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    labelText: '${l.t('cow_purchase_amount')}$opt',
                    prefixIcon: const Icon(Icons.currency_rupee_rounded),
                  ),
                  validator: (v) {
                    final t = (v ?? '').trim();
                    if (t.isEmpty) return null;
                    return Money.parseRupees(t) == null
                        ? l.t('v_amount')
                        : null;
                  },
                ),
                const SizedBox(height: 14),
                TextFormField(
                  controller: _notes,
                  minLines: 1,
                  maxLines: 3,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: InputDecoration(
                    labelText: '${l.t('cow_notes')}$opt',
                    prefixIcon: const Icon(Icons.notes_rounded),
                  ),
                ),
                if (_isEdit) ...[
                  const SizedBox(height: 14),
                  Card(
                    child: SwitchListTile(
                      value: !_active,
                      onChanged: (v) => setState(() => _active = !v),
                      title: Text(l.t('cow_sold')),
                      subtitle: Text(l.t('cow_sold_hint')),
                      activeThumbColor: AppColors.primaryDark,
                    ),
                  ),
                ],
                const SizedBox(height: 24),
                AsyncButton(
                  label: l.t('save'),
                  icon: Icons.check_rounded,
                  expand: true,
                  onPressed: _save,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
