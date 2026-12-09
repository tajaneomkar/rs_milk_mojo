import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/enums.dart';
import '../../../state/app_cubit.dart';
import '../auth/farm_setup_screen.dart';
import 'expenses_screen.dart';
import 'farm_settings_screen.dart';
import 'reports_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final farm = state.activeFarm;
        if (farm == null) return const SizedBox.shrink();

        return ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              child: ListTile(
                leading: const CircleAvatar(
                  backgroundColor: AppColors.primaryContainer,
                  child: Icon(Icons.agriculture, color: AppColors.primary),
                ),
                title: Text(
                  farm.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                subtitle: Text(
                  '${state.user?.email ?? ''} • ${state.isOwner ? l10n.owner : l10n.staff}',
                ),
                trailing: IconButton(
                  tooltip: 'Add Another Farm',
                  icon: const Icon(Icons.add_business_outlined),
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            const FarmSetupScreen(isSecondaryFarm: true),
                      ),
                    );
                  },
                ),
              ),
            ),
            const SizedBox(height: 10),
            Card(
              child: Column(
                children: [
                  ListTile(
                    leading: const Icon(Icons.shopping_bag_outlined,
                        color: AppColors.partial),
                    title: Text(l10n.t('expenses')),
                    subtitle: Text('${state.expenses.length} recorded'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ExpensesScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.bar_chart_outlined,
                        color: AppColors.primary),
                    title: Text(l10n.t('reports')),
                    subtitle: const Text(
                        'Production, Sales, Collections, Expenses & Cash Flow'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(builder: (_) => const ReportsScreen()),
                    ),
                  ),
                  const Divider(height: 1),
                  ListTile(
                    leading: const Icon(Icons.settings_outlined,
                        color: AppColors.secondary),
                    title: Text(l10n.t('settings')),
                    subtitle: const Text(
                        'Farm profile, default rate, language & staff'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute(
                          builder: (_) => const FarmSettingsScreen()),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            // Offline & Sync Panel
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          state.syncStatus.isOnline
                              ? Icons.cloud_done_outlined
                              : Icons.cloud_off,
                          color: state.syncStatus.isOnline
                              ? AppColors.paid
                              : AppColors.pendingSync,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            l10n.t('offline_sync'),
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                        ),
                        Switch(
                          value: state.syncStatus.isOnline,
                          onChanged: (val) =>
                              context.read<AppCubit>().setOnlineStatus(val),
                        ),
                      ],
                    ),
                    Text(
                      state.syncStatus.isOnline
                          ? 'Online mode — billing & payments active'
                          : 'Offline mode — milk & delivery drafts queued locally',
                      style: const TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Pending: ${state.syncStatus.pendingCount} • Failed/Conflicts: ${state.syncStatus.failedCount}'
                      '${state.syncStatus.lastSyncedAt != null ? ' • Last sync: ${DairyMath.formatDateDisplay(state.syncStatus.lastSyncedAt!)}' : ''}',
                      style: const TextStyle(fontSize: 12.5),
                    ),
                    if (state.syncQueue.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      for (final q in state.syncQueue)
                        Text(
                          '• ${q.kind.toUpperCase()} (${q.recordId}): ${q.state.value}${q.errorMessage != null ? ' — ${q.errorMessage}' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: q.state == SyncRecordState.failed
                                ? AppColors.overdue
                                : AppColors.pendingSync,
                          ),
                        ),
                    ],
                    if (state.syncStatus.pendingCount > 0 &&
                        state.syncStatus.isOnline) ...[
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () =>
                            context.read<AppCubit>().syncPending(),
                        icon: const Icon(Icons.sync),
                        label: Text(l10n.t('sync_now')),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            const SizedBox(height: 10),
            // Language Quick Switcher
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    const Icon(Icons.translate, color: AppColors.primary),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        l10n.t('language'),
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    SegmentedButton<String>(
                      segments: const [
                        ButtonSegment(value: 'en', label: Text('English')),
                        ButtonSegment(value: 'mr', label: Text('मराठी')),
                      ],
                      selected: {state.locale.languageCode},
                      onSelectionChanged: (s) =>
                          context.read<AppCubit>().setLanguage(s.first),
                    ),
                  ],
                ),
              ),
            ),
            if (state.auditEvents.isNotEmpty) ...[
              const SizedBox(height: 10),
              Card(
                child: ExpansionTile(
                  leading: const Icon(Icons.history),
                  title: Text(
                      'Recent Audit Activity (${state.auditEvents.length})'),
                  children: [
                    for (final ev in state.auditEvents.take(15))
                      ListTile(
                        dense: true,
                        title: Text(ev.summary),
                        subtitle: Text(
                          '${ev.action} • ${DairyMath.formatDateDisplay(ev.createdAt)}',
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              height: 48,
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.overdue,
                ),
                onPressed: () => context.read<AppCubit>().signOut(),
                icon: const Icon(Icons.logout),
                label: Text(l10n.t('sign_out')),
              ),
            ),
          ],
        );
      },
    );
  }
}
