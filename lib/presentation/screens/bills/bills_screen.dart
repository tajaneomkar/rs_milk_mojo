import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/billing/billing.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/common.dart';
import '../../widgets/month_selector.dart';
import '../customers/customer_form_screen.dart';
import 'bill_detail_screen.dart';
import 'bill_text.dart';
import 'payment_sheet.dart';

/// All customers' bills for one month (current month by default).
class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key});

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  Month _month = Month.current();

  /// Null means "All".
  BillStatus? _filter;
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('bill_title'))),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, _) {
          final cubit = context.read<FarmCubit>();
          if (cubit.customers.isEmpty) {
            return EmptyState(
              icon: Icons.receipt_long_outlined,
              title: l.t('bill_no_customers'),
              actionLabel: l.t('qa_add_customer'),
              onAction: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const CustomerFormScreen()),
              ),
            );
          }
          final all = cubit.bills(_month);
          var billed = 0, received = 0, outstanding = 0;
          for (final b in all) {
            billed += b.milkPaise;
            received += b.paidPaise;
            outstanding += b.duePaise;
          }
          final visible = all.where((b) {
            if (_filter != null && b.status != _filter) return false;
            return _query.isEmpty ||
                b.customer.name.toLowerCase().contains(_query) ||
                b.customer.phone.contains(_query);
          }).toList();
          final pad = pagePadding(context, top: 4, bottom: 24);

          final header = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              MonthSelector(
                month: _month,
                min: cubit.firstMonth,
                onChanged: (m) => setState(() => _month = m),
              ),
              const SizedBox(height: 12),
              SectionCard(
                child: Column(
                  children: [
                    InfoRow(
                      label: l.t('bill_total_billed'),
                      value: Money.format(billed),
                    ),
                    InfoRow(
                      label: l.t('bill_total_received'),
                      value: Money.format(received),
                      valueColor: AppColors.success,
                    ),
                    InfoRow(
                      label: l.t('bill_total_outstanding'),
                      value: Money.format(outstanding),
                      bold: true,
                      valueColor: outstanding > 0 ? AppColors.error : null,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 6),
              Text(
                l.t('bill_auto_note'),
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12.5,
                ),
              ),
              const SizedBox(height: 12),
              ChoiceChips<String>(
                values: const ['all', 'paid', 'unpaid', 'partial'],
                selected: _filter?.name ?? 'all',
                labelOf: (v) =>
                    l.t(v == 'all' ? 'bill_filter_all' : 'status_$v'),
                onSelected: (v) => setState(
                  () =>
                      _filter = v == 'all' ? null : BillStatus.values.byName(v),
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                onChanged: (v) =>
                    setState(() => _query = v.trim().toLowerCase()),
                textInputAction: TextInputAction.search,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l.t('bill_search_hint'),
                  prefixIcon: const Icon(Icons.search_rounded),
                ),
              ),
              const SizedBox(height: 12),
              if (visible.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    l.t(all.isEmpty ? 'bill_no_bills' : 'bill_no_match'),
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ),
            ],
          );

          return ListView.builder(
            padding: pad,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            itemCount: visible.length + 1,
            itemBuilder: (context, i) {
              if (i == 0) return PageBody(child: header);
              return PageBody(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _BillTile(bill: visible[i - 1], month: _month),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _BillTile extends StatelessWidget {
  const _BillTile({required this.bill, required this.month});

  final CustomerBill bill;
  final Month month;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final advance = bill.remainingPaise < 0;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) =>
                BillDetailScreen(customerId: bill.customer.id, month: month),
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InitialAvatar(
                    name: bill.customer.name,
                    inactive: !bill.customer.active,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          bill.customer.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 16,
                          ),
                        ),
                        Text(
                          '${qtyText(l, bill.milkMl)} • ${Money.format(bill.milkPaise)}',
                          style: const TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 13.5,
                          ),
                        ),
                        const SizedBox(height: 6),
                        StatusChip(status: bill.status, dense: true),
                      ],
                    ),
                  ),
                ],
              ),
              Wrap(
                alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Text(
                    '${l.t(advance ? 'bill_advance' : 'bill_remaining')}: '
                    '${Money.format(bill.remainingPaise.abs())}',
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: bill.remainingPaise > 0
                          ? AppColors.error
                          : AppColors.success,
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => showPaymentSheet(
                      context,
                      customer: bill.customer,
                      billMonth: month,
                    ),
                    icon: const Icon(Icons.payments_outlined, size: 20),
                    label: Text(l.t('bill_record_payment')),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
