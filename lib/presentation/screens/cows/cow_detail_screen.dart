import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/cow.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/expense.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import '../../widgets/month_selector.dart';
import '../expenses/expense_form_sheet.dart';
import '../expenses/expense_ui.dart';
import 'cow_form_screen.dart';
import 'cow_photo.dart';

class CowDetailScreen extends StatefulWidget {
  const CowDetailScreen({super.key, required this.cowId});

  final String cowId;

  @override
  State<CowDetailScreen> createState() => _CowDetailScreenState();
}

class _CowDetailScreenState extends State<CowDetailScreen> {
  Month _month = Month.current();
  List<Expense>? _all;
  Object? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final list = await context.read<FarmCubit>().expensesForCow(widget.cowId);
      if (mounted) {
        setState(() {
          _all = list;
          _error = null;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Month _minMonth(Cow cow) {
    var min = Month.of(cow.createdAt);
    final p = cow.purchaseDate;
    if (p != null && Month.of(p).isBefore(min)) min = Month.of(p);
    for (final e in _all ?? const <Expense>[]) {
      final m = Month.parse(e.month);
      if (m.isBefore(min)) min = m;
    }
    const floor = Month(2015, 1);
    if (min.isBefore(floor)) min = floor;
    final now = Month.current();
    return min.isAfter(now) ? now : min;
  }

  Future<void> _addExpense(Cow cow) =>
      showExpenseForm(context, kind: ExpenseKind.dairy, cowId: cow.id);

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return BlocConsumer<FarmCubit, FarmState>(
      // Expenses may change from the form sheet: reload this cow's list.
      listener: (context, _) => _load(),
      builder: (context, _) {
        final cow = context.read<FarmCubit>().cow(widget.cowId);
        if (cow == null) {
          return Scaffold(
            appBar: AppBar(),
            body: EmptyState(
              icon: Icons.pets_rounded,
              title: l.t('cow_not_found'),
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(
            title: Text(cow.name, overflow: TextOverflow.ellipsis),
            actions: [
              IconButton(
                tooltip: l.t('edit'),
                icon: const Icon(Icons.edit_outlined),
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => CowFormScreen(cow: cow)),
                ),
              ),
            ],
          ),
          body: SafeArea(child: _body(context, cow)),
        );
      },
    );
  }

  Widget _body(BuildContext context, Cow cow) {
    final l = context.l10n;
    final all = _all;
    final monthList = all?.where((e) => e.month == _month.key).toList();
    final monthTotal =
        monthList?.fold<int>(0, (s, e) => s + e.amountPaise) ?? 0;
    final allTotal = all?.fold<int>(0, (s, e) => s + e.amountPaise) ?? 0;
    final cubit = context.read<FarmCubit>();

    return PageBody(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: pagePadding(context, bottom: 32),
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CowPhoto(photoRef: cow.photoRef, size: 84),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            cow.name,
                            style: Theme.of(context).textTheme.titleLarge,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                          if (cow.breed.trim().isNotEmpty)
                            Text(
                              cow.breed,
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                              ),
                            ),
                          if (!cow.active) ...[
                            const SizedBox(height: 6),
                            TagChip(label: l.t('cow_sold')),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (cow.purchaseDate != null ||
                cow.purchasePaise != null ||
                cow.notes.trim().isNotEmpty) ...[
              const SizedBox(height: 12),
              SectionCard(
                title: l.t('cow_info'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (cow.purchaseDate != null)
                      InfoRow(
                        label: l.t('cow_purchase_date'),
                        value: l.date(cow.purchaseDate!),
                      ),
                    if (cow.purchasePaise != null)
                      InfoRow(
                        label: l.t('cow_purchase_amount'),
                        value: Money.format(cow.purchasePaise!),
                      ),
                    if (cow.notes.trim().isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        cow.notes,
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ],
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: () => _addExpense(cow),
              icon: const Icon(Icons.add_rounded),
              label: Text(l.t('cow_add_expense')),
            ),
            const SizedBox(height: 16),
            MonthSelector(
              month: _month,
              min: _minMonth(cow),
              onChanged: (m) => setState(() => _month = m),
            ),
            const SizedBox(height: 12),
            if (_error != null && all == null)
              ErrorView(message: errorMessage(context, _error!), onRetry: _load)
            else if (all == null)
              const Padding(padding: EdgeInsets.all(32), child: LoadingView())
            else ...[
              StatTile(
                label: l.t('cow_month_total'),
                value: Money.format(monthTotal),
                icon: Icons.receipt_long_rounded,
                hint: l.t('cow_all_time', {'amount': Money.format(allTotal)}),
              ),
              const SizedBox(height: 12),
              SectionCard(
                title: l.t('cow_expenses'),
                child: monthList!.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Text(
                          l.t('cow_no_expenses'),
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                          ),
                        ),
                      )
                    : Column(
                        children: [
                          for (var i = 0; i < monthList.length; i++) ...[
                            if (i > 0) const Divider(),
                            ExpenseTile(
                              expense: monthList[i],
                              onTap: () => showExpenseForm(
                                context,
                                kind: ExpenseKind.dairy,
                                existing: monthList[i],
                                cowId: cubit.cow(widget.cowId)?.id,
                              ),
                            ),
                          ],
                        ],
                      ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
