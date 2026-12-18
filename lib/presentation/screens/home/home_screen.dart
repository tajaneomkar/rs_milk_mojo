import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/enums.dart';
import '../../../state/farm_cubit.dart';
import '../../../state/session_cubit.dart';
import '../../shell/app_shell.dart';
import '../../widgets/common.dart';
import '../cows/cows_screen.dart';
import '../customers/customer_form_screen.dart';
import '../expenses/expense_form_sheet.dart';
import '../reports/reports_screen.dart';

/// Home: greeting, today's essentials and big shortcuts. Nothing more.
class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  String _greeting(L10n l) {
    final h = DateTime.now().hour;
    if (h < 12) return l.t('greeting_morning');
    if (h < 17) return l.t('greeting_afternoon');
    return l.t('greeting_evening');
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final farmerName = context.select(
      (SessionCubit c) => c.state.farm?.farmerName ?? '',
    );
    final dairyName = context.select(
      (SessionCubit c) => c.state.farm?.dairyName ?? '',
    );
    return Scaffold(
      body: SafeArea(
        child: BlocBuilder<FarmCubit, FarmState>(
          builder: (context, _) {
            final cubit = context.read<FarmCubit>();
            final d = cubit.dashboard();
            final monthLoaded = cubit.isMilkMonthLoaded(Month.current());
            return RefreshIndicator(
              onRefresh: cubit.refreshAll,
              child: ListView(
                padding: pagePadding(context, top: 16, bottom: 32),
                children: [
                  PageBody(
                    maxWidth: 980,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _Header(
                          greeting: '${_greeting(l)}, $farmerName',
                          dairyName: dairyName,
                          date: l.longDate(Dates.today()),
                        ),
                        const SizedBox(height: 16),
                        if (monthLoaded &&
                            !d.todayEntered &&
                            d.activeCustomers > 0) ...[
                          _TodayReminder(
                            onTap: () => AppShell.goTo(context, AppTab.milk),
                          ),
                          const SizedBox(height: 12),
                        ],
                        ResponsiveGrid(
                          minItemWidth: 250,
                          children: [
                            StatTile(
                              label: l.t('home_today_milk'),
                              value: Money.litres(d.todayMl),
                              icon: Icons.water_drop_rounded,
                            ),
                            StatTile(
                              label: l.t('home_today_sales'),
                              value: Money.format(d.todayPaise),
                              icon: Icons.currency_rupee_rounded,
                            ),
                            StatTile(
                              label:
                                  '${l.t('home_month_sales')} (${l.monthName(Dates.today().month)})',
                              value: Money.format(d.monthSalesPaise),
                              icon: Icons.receipt_long_rounded,
                              color: AppColors.secondary,
                              iconColor: AppColors.secondaryText,
                            ),
                            StatTile(
                              label: l.t('home_month_received'),
                              value: Money.format(d.monthReceivedPaise),
                              icon: Icons.savings_outlined,
                              color: AppColors.successBg,
                              iconColor: AppColors.success,
                            ),
                            StatTile(
                              label: l.t('home_outstanding'),
                              value: Money.format(d.outstandingPaise),
                              hint: l.t('home_outstanding_hint'),
                              icon: Icons.pending_actions_rounded,
                              color: AppColors.warningBg,
                              iconColor: AppColors.warningText,
                            ),
                            StatTile(
                              label: l.t('home_active_customers'),
                              value: '${d.activeCustomers}',
                              icon: Icons.people_rounded,
                              color: AppColors.lavender,
                              iconColor: AppColors.lavenderText,
                            ),
                          ],
                        ),
                        const SizedBox(height: 24),
                        Text(
                          l.t('quick_actions'),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 10),
                        const _QuickActions(),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.greeting,
    required this.dairyName,
    required this.date,
  });

  final String greeting;
  final String dairyName;
  final String date;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: AppColors.primaryLight,
        borderRadius: BorderRadius.circular(18),
      ),
      child: Row(
        children: [
          const BrandMark(size: 52),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  greeting,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (dairyName.isNotEmpty)
                  Text(
                    dairyName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w500),
                  ),
                const SizedBox(height: 2),
                Text(
                  date,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13.5,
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

class _TodayReminder extends StatelessWidget {
  const _TodayReminder({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.warningBg,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          child: Row(
            children: [
              const Icon(Icons.edit_note_rounded, color: AppColors.warningText),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  context.tr('today_not_entered'),
                  style: const TextStyle(
                    color: AppColors.warningText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.warningText,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _QuickActions extends StatelessWidget {
  const _QuickActions();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final actions = [
      (
        Icons.person_add_alt_1_rounded,
        l.t('qa_add_customer'),
        AppColors.primaryLight,
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const CustomerFormScreen())),
      ),
      (
        Icons.water_drop_rounded,
        l.t('qa_milk'),
        AppColors.secondary,
        () => AppShell.goTo(context, AppTab.milk),
      ),
      (
        Icons.receipt_long_rounded,
        l.t('qa_bills'),
        AppColors.lavender,
        () => AppShell.goTo(context, AppTab.bills),
      ),
      (
        Icons.payments_outlined,
        l.t('qa_expense'),
        AppColors.warningBg,
        () => showExpenseForm(context, kind: ExpenseKind.dairy),
      ),
      (
        Icons.pets_rounded,
        l.t('qa_cows'),
        AppColors.successBg,
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const CowsScreen())),
      ),
      (
        Icons.insights_rounded,
        l.t('qa_reports'),
        AppColors.secondary,
        () => Navigator.of(
          context,
        ).push(MaterialPageRoute(builder: (_) => const ReportsScreen())),
      ),
    ];
    return LayoutBuilder(
      builder: (context, c) {
        final cols = c.maxWidth >= 700 ? 3 : 2;
        const spacing = 12.0;
        // The first frame on web can be 0 wide; never go below zero.
        final w = ((c.maxWidth - spacing * (cols - 1)) / cols).clamp(
          0.0,
          double.infinity,
        );
        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: [
            for (final a in actions)
              SizedBox(
                width: w,
                child: _ActionTile(
                  icon: a.$1,
                  label: a.$2,
                  color: a.$3,
                  onTap: a.$4,
                ),
              ),
          ],
        );
      },
    );
  }
}

class _ActionTile extends StatelessWidget {
  const _ActionTile({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.card,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 96),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: color,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(icon, color: AppColors.textPrimary, size: 24),
                ),
                const SizedBox(height: 10),
                Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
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
