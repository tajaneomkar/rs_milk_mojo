import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../state/farm_cubit.dart';
import '../../../state/session_cubit.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import '../auth/farm_form.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  static const _version = '2.0.0';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final session = context.read<SessionCubit>();
    final farm = session.state.farm!;
    final email = session.state.user?.email ?? '';
    final localOnly = context.read<FarmCubit>().isLocalOnly;

    return Scaffold(
      appBar: AppBar(title: Text(l.t('settings_title'))),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: pagePadding(context, bottom: 32),
          child: PageBody(
            maxWidth: 600,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                FarmForm(
                  initial: farm,
                  submitLabel: l.t('save'),
                  submitIcon: Icons.check_rounded,
                  showRateNote: true,
                  applyLanguageImmediately: true,
                  onSubmit: (updated) async {
                    await session.updateFarm(updated);
                    if (context.mounted) {
                      showSuccess(context, context.tr('settings_saved'));
                    }
                  },
                ),
                const SizedBox(height: 20),
                SectionCard(
                  title: l.t('account'),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (email.isNotEmpty)
                        InfoRow(label: l.t('email'), value: email),
                      Row(
                        children: [
                          Icon(
                            localOnly
                                ? Icons.phone_android_rounded
                                : Icons.cloud_done_outlined,
                            size: 20,
                            color: localOnly
                                ? AppColors.warningText
                                : AppColors.success,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              l.t(
                                localOnly ? 'storage_local' : 'storage_cloud',
                              ),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      InfoRow(label: l.t('app_version'), value: _version),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.error,
                        ),
                        onPressed: () async {
                          final ok = await confirmAction(
                            context,
                            title: l.t('logout_confirm'),
                            confirmLabel: l.t('logout'),
                          );
                          if (ok && context.mounted) {
                            Navigator.of(context).popUntil((r) => r.isFirst);
                            await session.signOut();
                          }
                        },
                        icon: const Icon(Icons.logout_rounded),
                        label: Text(l.t('logout')),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
