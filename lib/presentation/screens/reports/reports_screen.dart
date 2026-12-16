import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/billing/billing.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import '../../widgets/month_selector.dart';

/// Simple monthly summary: sales, collections, expenses, profit, cash flow.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  Month _month = Month.current();
  Future<MonthReport>? _future;
  (Month, int)? _loadedFor;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('rep_title'))),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, state) {
          final cubit = context.read<FarmCubit>();
          final key = (_month, state.version);
          if (_loadedFor != key) {
            _loadedFor = key;
            _future = cubit.report(_month);
          }
          return ListView(
            padding: pagePadding(context, top: 4, bottom: 32),
            children: [
              PageBody(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    MonthSelector(
                      month: _month,
                      min: cubit.firstMonth,
                      onChanged: (m) => setState(() => _month = m),
                    ),
                    const SizedBox(height: 14),
                    FutureBuilder<MonthReport>(
                      future: _future,
                      builder: (context, snap) {
                        if (snap.connectionState != ConnectionState.done) {
                          return const Padding(
                            padding: EdgeInsets.all(32),
                            child: LoadingView(),
                          );
                        }
                        if (snap.hasError) {
                          return ErrorView(
                            message: errorMessage(context, snap.error!),
                            onRetry: () => setState(() => _loadedFor = null),
                          );
                        }
                        return _Body(report: snap.data!);
                      },
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({required this.report});

  final MonthReport report;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final r = report;
    Color? tone(int v) => v < 0 ? AppColors.error : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ResponsiveGrid(
          children: [
            StatTile(
              label: l.t('rep_milk'),
              value: Money.litres(r.milkMl),
              icon: Icons.water_drop_rounded,
            ),
            StatTile(
              label: l.t('rep_sales'),
              value: Money.format(r.salesPaise),
              icon: Icons.receipt_long_rounded,
              color: AppColors.secondary,
              iconColor: AppColors.secondaryText,
            ),
            StatTile(
              label: l.t('rep_received'),
              value: Money.format(r.receivedPaise),
              icon: Icons.savings_outlined,
              color: AppColors.successBg,
              iconColor: AppColors.success,
            ),
            StatTile(
              label: l.t('rep_outstanding'),
              value: Money.format(r.outstandingPaise),
              icon: Icons.pending_actions_rounded,
              color: AppColors.warningBg,
              iconColor: AppColors.warningText,
            ),
            StatTile(
              label: l.t('rep_dairy_exp'),
              value: Money.format(r.dairyExpensePaise),
              icon: Icons.agriculture_rounded,
            ),
            StatTile(
              label: l.t('rep_home_exp'),
              value: Money.format(r.householdExpensePaise),
              icon: Icons.home_work_outlined,
              color: AppColors.lavender,
              iconColor: AppColors.lavenderText,
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text(
          l.t('rep_results'),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 10),
        ResponsiveGrid(
          children: [
            StatTile(
              label: l.t('rep_profit'),
              value: Money.format(r.profitPaise),
              valueColor: tone(r.profitPaise),
              hint: l.t('rep_profit_hint'),
              icon: Icons.trending_up_rounded,
              color: AppColors.secondary,
              iconColor: AppColors.secondaryText,
            ),
            StatTile(
              label: l.t('rep_cash'),
              value: Money.format(r.cashFlowPaise),
              valueColor: tone(r.cashFlowPaise),
              hint: l.t('rep_cash_hint'),
              icon: Icons.account_balance_wallet_outlined,
              color: AppColors.secondary,
              iconColor: AppColors.secondaryText,
            ),
          ],
        ),
        const SizedBox(height: 12),
        Text(
          l.t('rep_home_note'),
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
      ],
    );
  }
}
