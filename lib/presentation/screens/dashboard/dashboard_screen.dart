import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/enums.dart';
import '../../../state/app_cubit.dart';

class DashboardScreen extends StatelessWidget {
  const DashboardScreen({
    super.key,
    required this.onRecordShift,
    required this.onOpenDeliverySheet,
    required this.onOpenBilling,
  });

  final VoidCallback onRecordShift;
  final VoidCallback onOpenDeliverySheet;
  final VoidCallback onOpenBilling;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final farm = state.activeFarm;
        if (farm == null) return const SizedBox.shrink();

        final now = DateTime.now();
        final todayKey = DairyMath.dateKey(now);
        final monthKey = DairyMath.periodKey(now.year, now.month);

        final todayProducedMl = state.productions
            .where((p) => p.dateKey == todayKey)
            .fold<int>(0, (s, p) => s + p.quantityMl);

        final todayDeliveredMl = state.deliveries
            .where((d) => d.dateKey == todayKey && d.status.isBillable)
            .fold<int>(0, (s, d) => s + d.quantityMl);

        // Billed Milk Sales (This Month): sum of confirmed deliveries or finalized invoice charges for current month
        final monthBilledSalesPaise = state.deliveries
            .where((d) => d.periodKey == monthKey && d.status.isBillable)
            .fold<int>(0, (s, d) => s + d.lineChargePaise);

        // Cash Actually Collected (This Month): non-reversed payments received this month
        final monthCollectionsPaise = state.payments
            .where((p) =>
                !p.reversed &&
                p.paymentDate.year == now.year &&
                p.paymentDate.month == now.month)
            .fold<int>(0, (s, p) => s + p.amountPaise);

        final monthExpensesPaise = state.expenses
            .where((e) =>
                e.expenseDate.year == now.year &&
                e.expenseDate.month == now.month)
            .fold<int>(0, (s, e) => s + e.amountPaise);

        final overdueInvoices = state.invoices
            .where((i) => i.effectiveStatus(now) == InvoiceStatus.overdue)
            .toList();
        final overdueTotalPaise =
            overdueInvoices.fold<int>(0, (s, i) => s + i.remainingPaise);

        final totalInvoiceOutstanding = state.invoices
            .where((i) => i.status != InvoiceStatus.draft)
            .fold<int>(0, (s, i) => s + i.remainingPaise);
        final totalAdjOutstanding = state.adjustments
            .where((a) => !a.reversed && a.amountPaise > 0)
            .fold<int>(0, (s, a) => s + a.remainingPaise);
        final totalCustomerCredits = state.customers
            .fold<int>(0, (s, c) => s + c.creditBalancePaise);
        final netOutstandingPaise =
            (totalInvoiceOutstanding + totalAdjOutstanding - totalCustomerCredits)
                .clamp(0, 1 << 50);

        final upcomingEvents = state.herdEvents
            .where((e) => !e.completed && e.followUpDate != null)
            .toList()
          ..sort((a, b) => a.followUpDate!.compareTo(b.followUpDate!));

        return RefreshIndicator(
          onRefresh: () => context.read<AppCubit>().refreshActiveFarm(),
          child: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Quick Actions Card
              Card(
                color: AppColors.primary,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${farm.name} • ${DairyMath.formatDateDisplay(now)}',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Default Rate: ${DairyMath.formatPaise(farm.defaultPricePerLitrePaise)}/L • Role: ${state.isOwner ? l10n.owner : l10n.staff}',
                        style: const TextStyle(color: Colors.white70),
                      ),
                      const SizedBox(height: 14),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilledButton.tonalIcon(
                            onPressed: onRecordShift,
                            icon: const Icon(Icons.water_drop_outlined),
                            label: Text(l10n.t('record_shift')),
                          ),
                          FilledButton.tonalIcon(
                            onPressed: onOpenDeliverySheet,
                            icon: const Icon(Icons.local_shipping_outlined),
                            label: Text(l10n.t('open_delivery_sheet')),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 14),
              // KPI Grid
              LayoutBuilder(
                builder: (context, constraints) {
                  final cols = constraints.maxWidth >= 900
                      ? 4
                      : (constraints.maxWidth >= 560 ? 2 : 1);
                  final width =
                      (constraints.maxWidth - (cols - 1) * 12) / cols;
                  return Wrap(
                    spacing: 12,
                    runSpacing: 12,
                    children: [
                      _StatCard(
                        width: width,
                        icon: Icons.opacity,
                        label: l10n.t('today_produced'),
                        value: DairyMath.formatMlAsLitres(todayProducedMl),
                        subtitle: '${state.cows.length} cows in herd',
                        color: AppColors.primary,
                      ),
                      _StatCard(
                        width: width,
                        icon: Icons.local_shipping,
                        label: l10n.t('today_delivered'),
                        value: DairyMath.formatMlAsLitres(todayDeliveredMl),
                        subtitle: 'Confirmed deliveries today',
                        color: AppColors.secondary,
                      ),
                      _StatCard(
                        width: width,
                        icon: Icons.receipt_long,
                        label: l10n.t('month_billed_sales'),
                        value: DairyMath.formatPaise(monthBilledSalesPaise),
                        subtitle: 'Confirmed milk value (billed/billable)',
                        color: AppColors.primaryLight,
                      ),
                      _StatCard(
                        width: width,
                        icon: Icons.payments,
                        label: l10n.t('month_collections'),
                        value: DairyMath.formatPaise(monthCollectionsPaise),
                        subtitle: 'Cash / UPI actually collected',
                        color: AppColors.paid,
                      ),
                      _StatCard(
                        width: width,
                        icon: Icons.shopping_bag_outlined,
                        label: l10n.t('month_expenses'),
                        value: DairyMath.formatPaise(monthExpensesPaise),
                        subtitle: 'Feed, vet, labour & farm costs',
                        color: AppColors.partial,
                      ),
                      _StatCard(
                        width: width,
                        icon: Icons.warning_amber_rounded,
                        label: l10n.t('overdue_bills'),
                        value:
                            '${overdueInvoices.length} (${DairyMath.formatPaise(overdueTotalPaise)})',
                        subtitle: 'Past due date with balance remaining',
                        color: overdueInvoices.isEmpty
                            ? AppColors.paid
                            : AppColors.overdue,
                        onTap: onOpenBilling,
                      ),
                      _StatCard(
                        width: width,
                        icon: Icons.account_balance_wallet_outlined,
                        label: l10n.t('total_outstanding'),
                        value: DairyMath.formatPaise(netOutstandingPaise),
                        subtitle: 'Open invoices + adjustments − credits',
                        color: netOutstandingPaise > 0
                            ? AppColors.overdue
                            : AppColors.paid,
                        onTap: onOpenBilling,
                      ),
                    ],
                  );
                },
              ),
              if (upcomingEvents.isNotEmpty) ...[
                const SizedBox(height: 16),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Upcoming Herd Follow-ups',
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        for (final ev in upcomingEvents.take(5))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.event,
                                color: AppColors.primary),
                            title: Text(
                              '${ev.type.displayLabel} — ${state.cows.where((c) => c.id == ev.cowId).map((c) => c.name).firstOrNull ?? ev.cowId}',
                            ),
                            subtitle: Text(
                              'Follow-up: ${DairyMath.formatDateDisplay(ev.followUpDate!)} • ${ev.notes}',
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.width,
    required this.icon,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.color,
    this.onTap,
  });

  final double width;
  final IconData icon;
  final String label;
  final String value;
  final String subtitle;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      child: Card(
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: color, size: 20),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        label,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  value,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: AppColors.textSecondary,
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
