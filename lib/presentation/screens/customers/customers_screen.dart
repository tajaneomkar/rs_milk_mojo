import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/billing/billing.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import 'customer_detail_screen.dart';
import 'customer_form_screen.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _search = TextEditingController();
  String _query = '';
  bool _showStopped = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _add() async {
    await Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CustomerFormScreen()));
  }

  void _open(Customer c) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => CustomerDetailScreen(customerId: c.id)),
    );
  }

  bool _matches(Customer c) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    final digits = q.replaceAll(RegExp(r'\D'), '');
    return c.name.toLowerCase().contains(q) ||
        (digits.isNotEmpty && c.phone.contains(digits));
  }

  Future<void> _refresh() async {
    try {
      await context.read<FarmCubit>().refreshAll();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('cust_title'))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _add,
        icon: const Icon(Icons.person_add_alt_1_rounded),
        label: Text(l.t('cust_add')),
      ),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, _) {
          final cubit = context.read<FarmCubit>();
          final all = cubit.customers;
          if (all.isEmpty) {
            return EmptyState(
              icon: Icons.people_outline_rounded,
              title: l.t('cust_empty_title'),
              message: l.t('cust_empty_msg'),
              actionLabel: l.t('cust_add'),
              onAction: _add,
            );
          }
          final list = all
              .where((c) => c.active != _showStopped && _matches(c))
              .toList();
          final month = Month.current();
          final pad = pagePadding(context, top: 0, bottom: 96);
          return PageBody(
            child: Column(
              children: [
                Padding(
                  padding: EdgeInsets.fromLTRB(pad.left, 4, pad.right, 8),
                  child: Column(
                    children: [
                      TextField(
                        controller: _search,
                        onChanged: (v) => setState(() => _query = v.trim()),
                        textInputAction: TextInputAction.search,
                        decoration: InputDecoration(
                          hintText: l.t('cust_search'),
                          prefixIcon: const Icon(Icons.search_rounded),
                          suffixIcon: _query.isEmpty
                              ? null
                              : IconButton(
                                  tooltip: l.t('close'),
                                  icon: const Icon(Icons.close_rounded),
                                  onPressed: () {
                                    _search.clear();
                                    setState(() => _query = '');
                                  },
                                ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ChoiceChips<bool>(
                          values: const [false, true],
                          selected: _showStopped,
                          labelOf: (stopped) {
                            final n = all
                                .where((c) => c.active != stopped)
                                .length;
                            return '${l.t(stopped ? 'cust_stopped' : 'cust_active')} ($n)';
                          },
                          onSelected: (v) => setState(() => _showStopped = v),
                        ),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _refresh,
                    child: list.isEmpty
                        ? ListView(
                            physics: const AlwaysScrollableScrollPhysics(),
                            children: [
                              const SizedBox(height: 48),
                              Center(
                                child: Text(
                                  l.t(
                                    _query.isNotEmpty
                                        ? 'cust_no_match'
                                        : 'cust_no_stopped',
                                  ),
                                  style: const TextStyle(
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          )
                        : ListView.separated(
                            physics: const AlwaysScrollableScrollPhysics(),
                            padding: EdgeInsets.fromLTRB(
                              pad.left,
                              0,
                              pad.right,
                              pad.bottom,
                            ),
                            itemCount: list.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, i) {
                              final c = list[i];
                              return _CustomerCard(
                                customer: c,
                                bill: cubit.bill(c, month),
                                balance: cubit.balance(c),
                                onTap: () => _open(c),
                              );
                            },
                          ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _CustomerCard extends StatelessWidget {
  const _CustomerCard({
    required this.customer,
    required this.bill,
    required this.balance,
    required this.onTap,
  });

  final Customer customer;
  final CustomerBill? bill;
  final int balance;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final c = customer;
    final shiftIcon = switch (c.shift) {
      ShiftChoice.morning => Icons.wb_sunny_outlined,
      ShiftChoice.evening => Icons.nights_stay_outlined,
      ShiftChoice.both => Icons.sync_rounded,
    };
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              InitialAvatar(name: c.name, inactive: !c.active),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      c.name,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w600,
                        fontSize: 16,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        TagChip(
                          label: Money.litres(c.quantityMl),
                          icon: Icons.water_drop_outlined,
                          color: AppColors.primaryLight,
                          textColor: AppColors.primaryDark,
                        ),
                        TagChip(label: l.t(c.shift.l10nKey), icon: shiftIcon),
                        if (bill != null && bill!.status != BillStatus.none)
                          StatusChip(status: bill!.status, dense: true),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Wrap(
                      spacing: 14,
                      runSpacing: 2,
                      children: [
                        if (bill != null)
                          _Amount(
                            label: l.t('cust_this_month'),
                            value: Money.format(bill!.milkPaise),
                          ),
                        if (balance > 0)
                          _Amount(
                            label: l.t('cust_due'),
                            value: Money.format(balance),
                            color: AppColors.error,
                          ),
                        if (balance < 0)
                          _Amount(
                            label: l.t('cust_advance'),
                            value: Money.format(-balance),
                            color: AppColors.success,
                          ),
                      ],
                    ),
                  ],
                ),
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

class _Amount extends StatelessWidget {
  const _Amount({required this.label, required this.value, this.color});

  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(
          text: '$label: ',
          style: const TextStyle(color: AppColors.textSecondary, fontSize: 13),
        ),
        TextSpan(
          text: value,
          style: TextStyle(
            fontWeight: FontWeight.w700,
            fontSize: 14,
            color: color ?? AppColors.textPrimary,
          ),
        ),
      ],
    ),
  );
}
