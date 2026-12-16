import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/cow.dart';
import '../../../domain/models/expense.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/common.dart';
import 'cow_detail_screen.dart';
import 'cow_form_screen.dart';
import 'cow_photo.dart';

class CowsScreen extends StatefulWidget {
  const CowsScreen({super.key});

  @override
  State<CowsScreen> createState() => _CowsScreenState();
}

class _CowsScreenState extends State<CowsScreen> {
  final Month _month = Month.current();
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _loadExpenses();
  }

  Future<void> _loadExpenses() async {
    if (_loading) return;
    _loading = true;
    try {
      await context.read<FarmCubit>().loadExpenses(_month);
    } catch (_) {
      // Totals are optional here; the list still works offline.
    } finally {
      _loading = false;
    }
  }

  void _add() => Navigator.of(
    context,
  ).push(MaterialPageRoute(builder: (_) => const CowFormScreen()));

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('cow_title'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_rounded),
        label: Text(l.t('cow_add')),
      ),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, _) {
          final cubit = context.read<FarmCubit>();
          final cows = cubit.cows;
          if (cows.isEmpty) {
            return EmptyState(
              icon: Icons.pets_rounded,
              title: l.t('cow_empty_title'),
              message: l.t('cow_empty_msg'),
              actionLabel: l.t('cow_add'),
              onAction: _add,
            );
          }
          final expenses = cubit.expenses(_month);
          if (expenses == null && !_loading) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) _loadExpenses();
            });
          }
          final totals = <String, int>{};
          for (final Expense e in expenses ?? const <Expense>[]) {
            if (e.cowId != null) {
              totals[e.cowId!] = (totals[e.cowId!] ?? 0) + e.amountPaise;
            }
          }
          return PageBody(
            child: ListView.separated(
              padding: pagePadding(context, bottom: 96),
              itemCount: cows.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (context, i) => _CowCard(
                cow: cows[i],
                monthTotal: expenses == null ? null : (totals[cows[i].id] ?? 0),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _CowCard extends StatelessWidget {
  const _CowCard({required this.cow, required this.monthTotal});

  final Cow cow;
  final int? monthTotal;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(builder: (_) => CowDetailScreen(cowId: cow.id)),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Opacity(
                opacity: cow.active ? 1 : 0.55,
                child: CowPhoto(photoRef: cow.photoRef, size: 56),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      cow.name,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 16.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (cow.breed.trim().isNotEmpty)
                      Text(
                        cow.breed,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    if (!cow.active) ...[
                      const SizedBox(height: 4),
                      TagChip(label: l.t('cow_sold')),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              if (monthTotal != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      l.t('cow_month_expense'),
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    Text(
                      Money.format(monthTotal!),
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15.5,
                      ),
                    ),
                  ],
                ),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.textSecondary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
