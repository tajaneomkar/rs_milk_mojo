import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../state/app_cubit.dart';

class FarmSetupScreen extends StatefulWidget {
  const FarmSetupScreen({super.key, this.isSecondaryFarm = false});

  final bool isSecondaryFarm;

  @override
  State<FarmSetupScreen> createState() => _FarmSetupScreenState();
}

class _FarmSetupScreenState extends State<FarmSetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _farmNameCtrl = TextEditingController();
  final _ownerNameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _priceCtrl = TextEditingController(text: '65');
  int _dueDay = 5;
  String _language = 'en';
  String _timeZone = 'Asia/Kolkata';
  Uint8List? _logoBytes;
  String? _logoName;

  @override
  void initState() {
    super.initState();
    final state = context.read<AppCubit>().state;
    _ownerNameCtrl.text = state.user?.displayName ?? '';
    _language = state.locale.languageCode;
  }

  @override
  void dispose() {
    _farmNameCtrl.dispose();
    _ownerNameCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLogo() async {
    final res = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: true,
    );
    if (res != null && res.files.isNotEmpty && res.files.first.bytes != null) {
      setState(() {
        _logoBytes = res.files.first.bytes;
        _logoName = res.files.first.name;
      });
    }
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final pricePaise = DairyMath.parseRupeesToPaise(_priceCtrl.text);
    if (pricePaise == null || pricePaise <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enter a valid price per litre.')),
      );
      return;
    }
    final ok = await context.read<AppCubit>().createFarm(
          name: _farmNameCtrl.text,
          ownerName: _ownerNameCtrl.text,
          phoneNumber: _phoneCtrl.text,
          address: _addressCtrl.text,
          defaultPricePerLitrePaise: pricePaise,
          preferredDueDay: _dueDay,
          languageCode: _language,
          timeZone: _timeZone,
          logoBytes: _logoBytes,
          logoFileName: _logoName,
        );
    if (ok && mounted && widget.isSecondaryFarm) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            title: Text(l10n.t('farm_setup')),
            actions: [
              if (!widget.isSecondaryFarm)
                TextButton.icon(
                  onPressed: () => context.read<AppCubit>().signOut(),
                  icon: const Icon(Icons.logout, color: Colors.white),
                  label: Text(
                    l10n.t('sign_out'),
                    style: const TextStyle(color: Colors.white),
                  ),
                ),
            ],
          ),
          body: Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 540),
                child: Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Form(
                      key: _formKey,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            l10n.t('farm_setup'),
                            style: Theme.of(context)
                                .textTheme
                                .titleLarge
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 4),
                          const Text(
                            'Currency: Indian Rupees (₹) • Unit: Litres (L). You can update all settings later.',
                            style: TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                          const SizedBox(height: 16),
                          TextFormField(
                            controller: _farmNameCtrl,
                            decoration: InputDecoration(
                              labelText: '${l10n.t('farm_name')} *',
                              prefixIcon: const Icon(Icons.home_work_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter farm name'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _ownerNameCtrl,
                            decoration: InputDecoration(
                              labelText: '${l10n.t('owner_name')} *',
                              prefixIcon: const Icon(Icons.person_outline),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? 'Enter owner name'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration: InputDecoration(
                              labelText: '${l10n.t('phone_number')} *',
                              prefixIcon: const Icon(Icons.phone_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().length < 7)
                                ? 'Enter valid phone number'
                                : null,
                          ),
                          const SizedBox(height: 12),
                          TextFormField(
                            controller: _addressCtrl,
                            decoration: InputDecoration(
                              labelText: l10n.t('farm_address'),
                              prefixIcon:
                                  const Icon(Icons.location_on_outlined),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: TextFormField(
                                  controller: _priceCtrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  decoration: InputDecoration(
                                    labelText:
                                        '${l10n.t('default_price_per_litre')} *',
                                    prefixText: '₹ ',
                                  ),
                                  validator: (v) {
                                    final p = DairyMath.parseRupeesToPaise(
                                        v ?? '');
                                    if (p == null || p <= 0) {
                                      return 'Enter valid rate';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<int>(
                                  value: _dueDay,
                                  decoration: InputDecoration(
                                    labelText: l10n.t('preferred_due_day'),
                                  ),
                                  items: List.generate(
                                    28,
                                    (i) => DropdownMenuItem(
                                      value: i + 1,
                                      child: Text('Day ${i + 1}'),
                                    ),
                                  ),
                                  onChanged: (v) =>
                                      setState(() => _dueDay = v ?? 5),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _language,
                                  decoration: InputDecoration(
                                    labelText: l10n.t('language'),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'en',
                                      child: Text('English'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'mr',
                                      child: Text('मराठी (Marathi)'),
                                    ),
                                  ],
                                  onChanged: (v) {
                                    final lang = v ?? 'en';
                                    setState(() => _language = lang);
                                    context.read<AppCubit>().setLanguage(lang);
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: DropdownButtonFormField<String>(
                                  value: _timeZone,
                                  decoration: InputDecoration(
                                    labelText: l10n.t('timezone'),
                                  ),
                                  items: const [
                                    DropdownMenuItem(
                                      value: 'Asia/Kolkata',
                                      child: Text('Asia/Kolkata (IST)'),
                                    ),
                                    DropdownMenuItem(
                                      value: 'UTC',
                                      child: Text('UTC'),
                                    ),
                                  ],
                                  onChanged: (v) => setState(
                                      () => _timeZone = v ?? 'Asia/Kolkata'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _pickLogo,
                            icon: const Icon(Icons.image_outlined),
                            label: Text(
                              _logoName == null
                                  ? 'Upload Farm Logo (optional)'
                                  : 'Selected: $_logoName',
                            ),
                          ),
                          const SizedBox(height: 20),
                          SizedBox(
                            height: 48,
                            child: FilledButton.icon(
                              onPressed: state.loading ? null : _submit,
                              icon: const Icon(Icons.check),
                              label: Text(l10n.t('create_farm')),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}
