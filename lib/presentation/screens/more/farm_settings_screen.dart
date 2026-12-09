import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/enums.dart';
import '../../../state/app_cubit.dart';

class FarmSettingsScreen extends StatefulWidget {
  const FarmSettingsScreen({super.key});

  @override
  State<FarmSettingsScreen> createState() => _FarmSettingsScreenState();
}

class _FarmSettingsScreenState extends State<FarmSettingsScreen> {
  final _nameCtrl = TextEditingController();
  final _ownerCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addrCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  int _dueDay = 5;
  String _language = 'en';
  String _timeZone = 'Asia/Kolkata';
  Uint8List? _logoBytes;
  String? _logoName;
  bool _initialized = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _ownerCtrl.dispose();
    _phoneCtrl.dispose();
    _addrCtrl.dispose();
    _priceCtrl.dispose();
    super.dispose();
  }

  void _syncFromFarm(AppState state) {
    if (_initialized || state.activeFarm == null) return;
    _initialized = true;
    final f = state.activeFarm!;
    _nameCtrl.text = f.name;
    _ownerCtrl.text = f.ownerName;
    _phoneCtrl.text = f.phoneNumber;
    _addrCtrl.text = f.address;
    _priceCtrl.text = DairyMath.paiseToInputString(f.defaultPricePerLitrePaise);
    _dueDay = f.preferredDueDay;
    _language = f.languageCode;
    _timeZone = f.timeZone;
  }

  Future<void> _inviteStaff(BuildContext context) async {
    final emailCtrl = TextEditingController();
    var role = FarmRole.staff;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Invite Staff / Co-Owner'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: emailCtrl,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(labelText: 'Email Address *'),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<FarmRole>(
                value: role,
                decoration: const InputDecoration(labelText: 'Role'),
                items: const [
                  DropdownMenuItem(
                    value: FarmRole.staff,
                    child: Text('Staff (Milk, Deliveries, Expenses)'),
                  ),
                  DropdownMenuItem(
                    value: FarmRole.owner,
                    child: Text('Owner (Full Access & Billing)'),
                  ),
                ],
                onChanged: (v) => setDlg(() => role = v ?? FarmRole.staff),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Send Invite'),
            ),
          ],
        ),
      ),
    );
    if (ok == true && context.mounted) {
      await context.read<AppCubit>().inviteStaff(
            email: emailCtrl.text,
            role: role,
          );
    }
    emailCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        _syncFromFarm(state);
        final farm = state.activeFarm;
        if (farm == null) return const SizedBox.shrink();
        final isOwner = state.isOwner;

        return Scaffold(
          appBar: AppBar(title: Text(l10n.t('settings'))),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        'Farm Details & Defaults',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: _nameCtrl,
                        enabled: isOwner,
                        decoration: InputDecoration(
                            labelText: l10n.t('farm_name')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _ownerCtrl,
                        enabled: isOwner,
                        decoration: InputDecoration(
                            labelText: l10n.t('owner_name')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _phoneCtrl,
                        enabled: isOwner,
                        decoration: InputDecoration(
                            labelText: l10n.t('phone_number')),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _addrCtrl,
                        enabled: isOwner,
                        decoration: InputDecoration(
                            labelText: l10n.t('farm_address')),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _priceCtrl,
                              enabled: isOwner,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: InputDecoration(
                                labelText: l10n.t('default_price_per_litre'),
                                prefixText: '₹ ',
                              ),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: _dueDay,
                              decoration: InputDecoration(
                                  labelText: l10n.t('preferred_due_day')),
                              items: List.generate(
                                28,
                                (i) => DropdownMenuItem(
                                  value: i + 1,
                                  child: Text('Day ${i + 1}'),
                                ),
                              ),
                              onChanged: isOwner
                                  ? (v) => setState(() => _dueDay = v ?? 5)
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _language,
                              decoration: InputDecoration(
                                  labelText: l10n.t('language')),
                              items: const [
                                DropdownMenuItem(
                                    value: 'en', child: Text('English')),
                                DropdownMenuItem(
                                    value: 'mr', child: Text('मराठी (Marathi)')),
                              ],
                              onChanged: (v) {
                                final lang = v ?? 'en';
                                setState(() => _language = lang);
                                context.read<AppCubit>().setLanguage(lang);
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _timeZone,
                              decoration: InputDecoration(
                                  labelText: l10n.t('timezone')),
                              items: const [
                                DropdownMenuItem(
                                  value: 'Asia/Kolkata',
                                  child: Text('Asia/Kolkata'),
                                ),
                                DropdownMenuItem(
                                  value: 'UTC',
                                  child: Text('UTC'),
                                ),
                              ],
                              onChanged: isOwner
                                  ? (v) => setState(
                                      () => _timeZone = v ?? 'Asia/Kolkata')
                                  : null,
                            ),
                          ),
                        ],
                      ),
                      if (isOwner) ...[
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () async {
                            final res = await FilePicker.platform.pickFiles(
                              type: FileType.image,
                              withData: true,
                            );
                            if (res != null &&
                                res.files.isNotEmpty &&
                                res.files.first.bytes != null) {
                              setState(() {
                                _logoBytes = res.files.first.bytes;
                                _logoName = res.files.first.name;
                              });
                            }
                          },
                          icon: const Icon(Icons.image_outlined),
                          label: Text(_logoName == null
                              ? 'Update Farm Logo'
                              : 'Selected: $_logoName'),
                        ),
                        const SizedBox(height: 12),
                        FilledButton.icon(
                          onPressed: () async {
                            final pricePaise =
                                DairyMath.parseRupeesToPaise(_priceCtrl.text);
                            if (pricePaise == null || pricePaise <= 0) return;
                            await context.read<AppCubit>().updateFarmSettings(
                                  farm.copyWith(
                                    name: _nameCtrl.text.trim(),
                                    ownerName: _ownerCtrl.text.trim(),
                                    phoneNumber: _phoneCtrl.text.trim(),
                                    address: _addrCtrl.text.trim(),
                                    defaultPricePerLitrePaise: pricePaise,
                                    preferredDueDay: _dueDay,
                                    languageCode: _language,
                                    timeZone: _timeZone,
                                  ),
                                  logoBytes: _logoBytes,
                                  logoFileName: _logoName,
                                );
                          },
                          icon: const Icon(Icons.save),
                          label: const Text('Save Farm Settings'),
                        ),
                      ] else
                        Padding(
                          padding: const EdgeInsets.only(top: 10),
                          child: Text(
                            l10n.t('owner_only_note'),
                            style: const TextStyle(color: AppColors.textSecondary),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            l10n.t('staff_management'),
                            style: Theme.of(context)
                                .textTheme
                                .titleMedium
                                ?.copyWith(fontWeight: FontWeight.bold),
                          ),
                          if (isOwner)
                            OutlinedButton.icon(
                              onPressed: () => _inviteStaff(context),
                              icon: const Icon(Icons.person_add_alt),
                              label: const Text('Invite'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      for (final m in state.members)
                        ListTile(
                          dense: true,
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            m.isOwner
                                ? Icons.admin_panel_settings
                                : Icons.badge_outlined,
                            color: AppColors.primary,
                          ),
                          title: Text(m.displayName.isEmpty
                              ? m.email
                              : m.displayName),
                          subtitle: Text(m.email),
                          trailing: Chip(
                            label: Text(m.role.value.toUpperCase()),
                          ),
                        ),
                      if (state.invites.isNotEmpty) ...[
                        const Divider(),
                        const Text(
                          'Pending Invitations',
                          style: TextStyle(fontWeight: FontWeight.w600),
                        ),
                        for (final inv in state.invites)
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(inv.email),
                            subtitle: Text(
                                '${inv.role.value.toUpperCase()} • ${inv.status}'),
                          ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
