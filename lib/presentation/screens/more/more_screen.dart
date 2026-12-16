import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/models/enums.dart';
import '../../../state/session_cubit.dart';
import '../../widgets/common.dart';
import '../cows/cows_screen.dart';
import '../expenses/expenses_screen.dart';
import '../reports/reports_screen.dart';
import '../settings/settings_screen.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    void open(Widget screen) =>
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => screen));

    final items = [
      (
        Icons.pets_rounded,
        'more_cows',
        'more_cows_sub',
        AppColors.successBg,
        () => open(const CowsScreen()),
      ),
      (
        Icons.agriculture_rounded,
        'more_dairy_exp',
        'more_dairy_exp_sub',
        AppColors.primaryLight,
        () => open(const ExpensesScreen(kind: ExpenseKind.dairy)),
      ),
      (
        Icons.home_work_outlined,
        'more_home_exp',
        'more_home_exp_sub',
        AppColors.lavender,
        () => open(const ExpensesScreen(kind: ExpenseKind.household)),
      ),
      (
        Icons.insights_rounded,
        'more_reports',
        'more_reports_sub',
        AppColors.secondary,
        () => open(const ReportsScreen()),
      ),
      (
        Icons.settings_outlined,
        'more_settings',
        'more_settings_sub',
        AppColors.warningBg,
        () => open(const SettingsScreen()),
      ),
    ];

    return Scaffold(
      appBar: AppBar(title: Text(l.t('nav_more'))),
      body: ListView(
        padding: pagePadding(context, bottom: 32),
        children: [
          PageBody(
            maxWidth: 640,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Card(
                  child: Column(
                    children: [
                      for (var i = 0; i < items.length; i++) ...[
                        if (i > 0) const Divider(indent: 72),
                        _MoreTile(
                          icon: items[i].$1,
                          title: l.t(items[i].$2),
                          subtitle: l.t(items[i].$3),
                          color: items[i].$4,
                          onTap: items[i].$5,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Card(
                  child: _MoreTile(
                    icon: Icons.logout_rounded,
                    title: l.t('logout'),
                    color: AppColors.errorBg,
                    iconColor: AppColors.error,
                    onTap: () async {
                      final ok = await confirmAction(
                        context,
                        title: l.t('logout_confirm'),
                        confirmLabel: l.t('logout'),
                      );
                      if (ok && context.mounted) {
                        await context.read<SessionCubit>().signOut();
                      }
                    },
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MoreTile extends StatelessWidget {
  const _MoreTile({
    required this.icon,
    required this.title,
    this.subtitle,
    required this.color,
    this.iconColor = AppColors.textPrimary,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Icon(icon, color: iconColor),
      ),
      title: Text(
        title,
        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 16),
      ),
      subtitle: subtitle == null ? null : Text(subtitle!),
      trailing: const Icon(Icons.chevron_right_rounded),
    );
  }
}
