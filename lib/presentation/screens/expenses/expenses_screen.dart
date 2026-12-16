import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/expense.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import '../../widgets/month_selector.dart';
import 'expense_form_sheet.dart';
import 'expense_ui.dart';

/// Monthly list of dairy or household expenses.
class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key, required this.kind});

  final ExpenseKind kind;

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  Month _month = Month.current();
  Object? _error;

  bool get _isDairy => widget.kind == ExpenseKind.dairy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  bool _loading = false;

  Future<void> _load({bool refresh = false}) async {
    if (_loading && !refresh) return;
    _loading = true;
    if (_error != null) setState(() => _error = null);
    try {
      await context.read<FarmCubit>().loadExpenses(_month, refresh: refresh);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    } finally {
      _loading = false;
    }
  }

  /// The month's cache can be cleared after an edit; load it again.
  void _ensureLoaded(FarmCubit cubit) {
    if (cubit.expenses(_month) == null && _error == null && !_loading) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load();
      });
    }
  }

  Month _minMonth(FarmCubit cubit) {
    final created = Month.of(cubit.farm.createdAt);
    final first = cubit.firstMonth;
    var min = created.isBefore(first) ? created : first;
    final floor = const Month(2015, 1);
    if (min.isBefore(floor)) min = floor;
    return min;
  }

  void _add() => showExpenseForm(context, kind: widget.kind);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t(_isDairy ? 'exp_dairy_title' : 'exp_home_title')),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.add_rounded),
        label: Text(l.t('exp_add')),
      ),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, _) {
          final cubit = context.read<FarmCubit>();
          _ensureLoaded(cubit);
          final all = cubit.expenses(_month);
          final list = all?.where((e) => e.kind == widget.kind).toList();
          return PageBody(
            child: RefreshIndicator(
              onRefresh: () => _load(refresh: true),
              child: CustomScrollView(
                slivers: [
                  SliverPadding(
                    padding: pagePadding(context, bottom: 0),
                    sliver: SliverToBoxAdapter(
                      child: MonthSelector(
                        month: _month,
                        min: _minMonth(cubit),
                        onChanged: (m) {
                          setState(() => _month = m);
                          _load();
                        },
                      ),
                    ),
                  ),
                  if (_error != null && list == null)
                    SliverFillRemaining(
                      hasScrollBody: false,
                      child: ErrorView(
                        message: errorMessage(context, _error!),
                        onRetry: _load,
                      ),
                    )
                  else if (list == null)
                    const SliverFillRemaining(
                      hasScrollBody: false,
                      child: LoadingView(),
                    )
                  else
                    ..._content(context, cubit, list),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<Widget> _content(
    BuildContext context,
    FarmCubit cubit,
    List<Expense> list,
  ) {
    final l = context.l10n;
    final total = list.fold<int>(0, (s, e) => s + e.amountPaise);
    final pad = pagePadding(context, top: 12, bottom: 0);

    final byCat = <ExpenseCategory, int>{};
    for (final e in list) {
      byCat[e.category] = (byCat[e.category] ?? 0) + e.amountPaise;
    }
    final cats = byCat.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));

    final header = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StatTile(
          label: l.t('exp_month_total'),
          value: Money.format(total),
          icon: _isDairy ? Icons.storefront_rounded : Icons.home_rounded,
          color: _isDairy ? AppColors.primaryLight : AppColors.lavender,
          iconColor: _isDairy ? AppColors.primaryDark : AppColors.lavenderText,
        ),
        const SizedBox(height: 10),
        _Note(text: l.t(_isDairy ? 'exp_cow_note' : 'exp_home_note')),
        if (_isDairy && cats.length > 1) ...[
          const SizedBox(height: 12),
          SectionCard(
            title: l.t('exp_by_category'),
            child: Column(
              children: [
                for (final c in cats)
                  InfoRow(
                    label: l.t(c.key.l10nKey),
                    value: Money.format(c.value),
                  ),
              ],
            ),
          ),
        ],
      ],
    );

    if (list.isEmpty) {
      return [
        SliverPadding(
          padding: pad,
          sliver: SliverToBoxAdapter(child: header),
        ),
        SliverFillRemaining(
          hasScrollBody: false,
          child: EmptyState(
            icon: Icons.receipt_long_rounded,
            title: l.t('exp_empty_title'),
            message: l.t('exp_empty_msg'),
            actionLabel: l.t('exp_add'),
            onAction: _add,
          ),
        ),
      ];
    }

    return [
      SliverPadding(
        padding: pad,
        sliver: SliverToBoxAdapter(child: header),
      ),
      SliverPadding(
        padding: pagePadding(context, top: 16, bottom: 0),
        sliver: SliverToBoxAdapter(
          child: Text(
            l.t('exp_list'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
      ),
      SliverPadding(
        padding: pagePadding(context, top: 6, bottom: 96),
        sliver: SliverList.separated(
          itemCount: list.length,
          separatorBuilder: (_, __) => const Divider(),
          itemBuilder: (context, i) {
            final e = list[i];
            final cow = e.cowId == null ? null : cubit.cow(e.cowId!);
            return ExpenseTile(
              expense: e,
              cowName: cow?.name,
              onTap: () =>
                  showExpenseForm(context, kind: widget.kind, existing: e),
            );
          },
        ),
      ),
    ];
  }
}

class _Note extends StatelessWidget {
  const _Note({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.secondary,
      borderRadius: BorderRadius.circular(12),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Icon(
          Icons.info_outline_rounded,
          size: 20,
          color: AppColors.secondaryText,
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              color: AppColors.secondaryText,
              fontSize: 13.5,
            ),
          ),
        ),
      ],
    ),
  );
}
