import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/monthly_invoice.dart';
import '../../../domain/services/billing_engine.dart';
import '../../../state/app_cubit.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/filter_chip_bar.dart';
import '../../widgets/status_badge.dart';
import 'invoice_detail_screen.dart';
import 'whatsapp_bill_sheet.dart';

class BillingScreen extends StatefulWidget {
  const BillingScreen({super.key});

  @override
  State<BillingScreen> createState() => _BillingScreenState();
}

class _BillingScreenState extends State<BillingScreen> {
  late int _year;
  late int _month;
  InvoiceStatus? _statusFilter;
  String _search = '';
  String? _selectedInvoiceId;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
  }

  void _selectPreviousMonth() {
    setState(() {
      if (_month == 1) {
        _month = 12;
        _year -= 1;
      } else {
        _month -= 1;
      }
      _selectedInvoiceId = null;
    });
  }

  void _clearFilters() {
    setState(() {
      _statusFilter = null;
      _search = '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 920;

    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final farm = state.activeFarm;
        if (farm == null) return const SizedBox.shrink();

        final periodKey = DairyMath.periodKey(_year, _month);
        final now = DateTime.now();
        final isOwner = state.isOwner;
        final isOnline = state.syncStatus.isOnline;

        // Build unified list: finalized invoices for period + draft previews for active/delivering customers without finalized invoice
        final finalizedByCustomer = <String, MonthlyInvoice>{};
        for (final inv in state.invoices) {
          if (inv.periodKey == periodKey) {
            finalizedByCustomer[inv.customerId] = inv;
          }
        }

        final entries = <({Customer customer, MonthlyInvoice invoice, bool isDraft})>[];
        for (final c in state.customers) {
          final finalized = finalizedByCustomer[c.id];
          if (finalized != null) {
            entries.add((customer: c, invoice: finalized, isDraft: false));
          } else {
            final draft =
                context.read<AppCubit>().buildDraftForCustomer(c, _year, _month);
            if (!c.archived || draft.lineItems.isNotEmpty) {
              entries.add((customer: c, invoice: draft, isDraft: true));
            }
          }
        }

        final filtered = entries.where((e) {
          if (_search.isNotEmpty &&
              !e.customer.name.toLowerCase().contains(_search.toLowerCase())) {
            return false;
          }
          if (_statusFilter != null) {
            final st = e.isDraft
                ? InvoiceStatus.draft
                : e.invoice.effectiveStatus(now);
            if (st != _statusFilter) return false;
          }
          return true;
        }).toList();

        final draftCount = entries.where((e) => e.isDraft && e.invoice.lineItems.isNotEmpty).length;

        final activeTags = <ActiveFilterTag>[
          if (_statusFilter != null)
            ActiveFilterTag(
              label: 'Status: ${_statusFilter!.value}',
              onRemove: () => setState(() => _statusFilter = null),
            ),
          if (_search.isNotEmpty)
            ActiveFilterTag(
              label: 'Search: $_search',
              onRemove: () => setState(() => _search = ''),
            ),
        ];

        final listPane = Column(
          children: [
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.all(12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      DropdownButton<int>(
                        value: _month,
                        items: List.generate(
                          12,
                          (i) => DropdownMenuItem(
                            value: i + 1,
                            child: Text(
                              DairyMath.formatShortMonthYear(_year, i + 1)
                                  .split(' ')
                                  .first,
                            ),
                          ),
                        ),
                        onChanged: (m) => setState(() {
                          _month = m ?? _month;
                          _selectedInvoiceId = null;
                        }),
                      ),
                      DropdownButton<int>(
                        value: _year,
                        items: [now.year - 2, now.year - 1, now.year, now.year + 1]
                            .map((y) =>
                                DropdownMenuItem(value: y, child: Text('$y')))
                            .toList(),
                        onChanged: (y) => setState(() {
                          _year = y ?? _year;
                          _selectedInvoiceId = null;
                        }),
                      ),
                      OutlinedButton.icon(
                        onPressed: _selectPreviousMonth,
                        icon: const Icon(Icons.history, size: 18),
                        label: const Text('Previous Month'),
                      ),
                      if (isOwner && draftCount > 0)
                        FilledButton.icon(
                          onPressed: isOnline
                              ? () async {
                                  final created = await context
                                      .read<AppCubit>()
                                      .bulkFinalizeInvoices(
                                        year: _year,
                                        month: _month,
                                      );
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Finalized ${created.length} monthly bills for $periodKey.',
                                        ),
                                      ),
                                    );
                                  }
                                }
                              : null,
                          icon: const Icon(Icons.done_all),
                          label: Text('Bulk Finalize ($draftCount)'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  TextField(
                    decoration: const InputDecoration(
                      hintText: 'Filter by customer name...',
                      prefixIcon: Icon(Icons.search),
                      isDense: true,
                    ),
                    onChanged: (v) => setState(() => _search = v.trim()),
                  ),
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('All'),
                          selected: _statusFilter == null,
                          onSelected: (_) =>
                              setState(() => _statusFilter = null),
                        ),
                        const SizedBox(width: 6),
                        for (final st in InvoiceStatus.values) ...[
                          FilterChip(
                            label: Text(l10n.t(st.value)),
                            selected: _statusFilter == st,
                            onSelected: (_) =>
                                setState(() => _statusFilter = st),
                          ),
                          const SizedBox(width: 6),
                        ],
                      ],
                    ),
                  ),
                  FilterChipBar(
                    activeTags: activeTags,
                    onClearAll: _clearFilters,
                  ),
                ],
              ),
            ),
            Expanded(
              child: filtered.isEmpty
                  ? const EmptyStateView(
                      icon: Icons.receipt_long_outlined,
                      title: 'No Bills Match Filters',
                      subtitle:
                          'Try selecting another billing month or clearing filters.',
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 8, 12, 80),
                      itemCount: filtered.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (context, idx) {
                        final item = filtered[idx];
                        final inv = item.invoice;
                        final cust = item.customer;
                        final st = item.isDraft
                            ? InvoiceStatus.draft
                            : inv.effectiveStatus(now);
                        final live = BillingEngine.computeLiveSummary(
                          invoice: inv,
                          customer: cust,
                          allCustomerInvoices: state.invoices,
                          allCustomerAdjustments: state.adjustments,
                        );
                        final isSelected =
                            isWide && !item.isDraft && _selectedInvoiceId == inv.id;

                        return Card(
                          color: isSelected
                              ? AppColors.primaryContainer.withValues(alpha: 0.45)
                              : null,
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            cust.name,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 15,
                                            ),
                                          ),
                                          Text(
                                            '${inv.invoiceNumber} • ${DairyMath.formatMlAsLitres(inv.totalLitresMl)}',
                                            style: const TextStyle(
                                              fontSize: 12.5,
                                              color: AppColors.textSecondary,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    StatusBadge.invoice(context, st),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 14,
                                  runSpacing: 4,
                                  children: [
                                    Text(
                                        'Milk: ${DairyMath.formatPaise(inv.newMilkChargesPaise)}'),
                                    Text(
                                        'Prev Bal: ${DairyMath.formatPaise(live.earlierUnpaidTotalPaise)}'),
                                    Text(
                                      'Payable: ${DairyMath.formatPaise(live.amountPayablePaise)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        color: AppColors.primary,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 6,
                                  children: [
                                    if (item.isDraft && isOwner)
                                      FilledButton.icon(
                                        onPressed: isOnline
                                            ? () async {
                                                final finalized = await context
                                                    .read<AppCubit>()
                                                    .finalizeInvoice(
                                                      customerId: cust.id,
                                                      year: _year,
                                                      month: _month,
                                                    );
                                                if (finalized != null &&
                                                    isWide &&
                                                    mounted) {
                                                  setState(() =>
                                                      _selectedInvoiceId =
                                                          finalized.id);
                                                }
                                              }
                                            : null,
                                        icon: const Icon(Icons.lock_outline,
                                            size: 18),
                                        label: const Text('Finalize Bill'),
                                      )
                                    else if (!item.isDraft) ...[
                                      OutlinedButton.icon(
                                        onPressed: () {
                                          if (isWide) {
                                            setState(() =>
                                                _selectedInvoiceId = inv.id);
                                          } else {
                                            Navigator.of(context).push(
                                              MaterialPageRoute(
                                                builder: (_) =>
                                                    InvoiceDetailScreen(
                                                        invoiceId: inv.id),
                                              ),
                                            );
                                          }
                                        },
                                        icon: const Icon(Icons.visibility_outlined,
                                            size: 18),
                                        label: const Text('View / Pay'),
                                      ),
                                      FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: AppColors.whatsapp,
                                        ),
                                        onPressed: () {
                                          showModalBottomSheet<void>(
                                            context: context,
                                            isScrollControlled: true,
                                            useSafeArea: true,
                                            builder: (_) => WhatsAppBillSheet(
                                              customerId: cust.id,
                                              invoice: inv,
                                            ),
                                          );
                                        },
                                        icon: const Icon(Icons.chat, size: 18),
                                        label: Text(l10n.sendBillOnWhatsApp),
                                      ),
                                    ],
                                  ],
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );

        if (!isWide) return listPane;

        final defaultInv = filtered
            .where((e) => !e.isDraft)
            .map((e) => e.invoice.id)
            .firstOrNull;
        final activeId = _selectedInvoiceId ?? defaultInv;

        return Row(
          children: [
            SizedBox(width: 430, child: listPane),
            const VerticalDivider(width: 1),
            Expanded(
              child: activeId == null
                  ? const EmptyStateView(
                      icon: Icons.receipt_outlined,
                      title: 'Select a Finalized Invoice',
                      subtitle:
                          'Finalize a draft bill or choose an invoice on the left to record payments, export PDF, or share on WhatsApp.',
                    )
                  : InvoiceDetailScreen(
                      key: ValueKey(activeId),
                      invoiceId: activeId,
                      embedded: true,
                    ),
            ),
          ],
        );
      },
    );
  }
}
