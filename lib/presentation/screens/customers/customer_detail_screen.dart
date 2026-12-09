import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/services/billing_engine.dart';
import '../../../domain/services/pdf_export_service.dart';
import '../../../state/app_cubit.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/status_badge.dart';
import '../billing/invoice_detail_screen.dart';
import '../billing/whatsapp_bill_sheet.dart';
import 'customer_form_dialog.dart';

enum _PeriodMode { month, year, custom }

class CustomerDetailScreen extends StatefulWidget {
  const CustomerDetailScreen({
    super.key,
    required this.customerId,
    this.embedded = false,
  });

  final String customerId;
  final bool embedded;

  @override
  State<CustomerDetailScreen> createState() => _CustomerDetailScreenState();
}

class _CustomerDetailScreenState extends State<CustomerDetailScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  _PeriodMode _periodMode = _PeriodMode.year;
  late int _selectedYear;
  late int _selectedMonth;
  late DateTime _customStart;
  late DateTime _customEnd;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
    final now = DateTime.now();
    _selectedYear = now.year;
    _selectedMonth = now.month;
    _customStart = DateTime(now.year, now.month - 11, 1);
    _customEnd = now;
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  ({DateTime start, DateTime end}) _effectiveRange() {
    switch (_periodMode) {
      case _PeriodMode.month:
        final days = DairyMath.daysInMonth(_selectedYear, _selectedMonth);
        return (
          start: DateTime(_selectedYear, _selectedMonth, 1),
          end: DateTime(_selectedYear, _selectedMonth, days, 23, 59, 59),
        );
      case _PeriodMode.year:
        return (
          start: DateTime(_selectedYear, 1, 1),
          end: DateTime(_selectedYear, 12, 31, 23, 59, 59),
        );
      case _PeriodMode.custom:
        return (
          start: DateTime(_customStart.year, _customStart.month, _customStart.day),
          end: DateTime(_customEnd.year, _customEnd.month, _customEnd.day, 23, 59, 59),
        );
    }
  }

  Future<void> _exportPdf(AppState state, Customer customer, int outstanding) async {
    final range = _effectiveRange();
    final bytes = await PdfExportService.generateCustomerStatementPdf(
      farm: state.activeFarm!,
      customer: customer,
      startDate: range.start,
      endDate: range.end,
      deliveries: state.deliveries,
      invoices: state.invoices,
      payments: state.payments,
      liveOutstandingPaise: outstanding,
    );
    await PdfExportService.shareOrDownloadPdf(
      bytes,
      filename: 'statement_${customer.name.replaceAll(' ', '_')}.pdf',
    );
  }

  Future<void> _exportCsv(AppState state, Customer customer) async {
    final range = _effectiveRange();
    final csv = PdfExportService.buildCustomerStatementCsv(
      customer: customer,
      startDate: range.start,
      endDate: range.end,
      deliveries: state.deliveries,
      payments: state.payments,
    );
    final xfile = XFile.fromData(
      utf8.encode(csv),
      mimeType: 'text/csv',
      name: 'statement_${customer.name.replaceAll(' ', '_')}.csv',
    );
    await Share.shareXFiles([xfile], text: '${customer.name} Statement CSV');
  }

  Future<void> _openWhatsAppMonthPicker(
    BuildContext context,
    AppState state,
    Customer customer,
  ) async {
    final now = DateTime.now();
    var yr = _selectedYear;
    var mo = _selectedMonth;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Select Bill Month & Year'),
          content: Row(
            children: [
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: mo,
                  decoration: const InputDecoration(labelText: 'Month'),
                  items: List.generate(
                    12,
                    (i) => DropdownMenuItem(
                      value: i + 1,
                      child: Text(
                        DairyMath.formatShortMonthYear(yr, i + 1).split(' ').first,
                      ),
                    ),
                  ),
                  onChanged: (v) => setDlg(() => mo = v ?? mo),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: DropdownButtonFormField<int>(
                  value: yr,
                  decoration: const InputDecoration(labelText: 'Year'),
                  items: [now.year - 2, now.year - 1, now.year, now.year + 1]
                      .map((y) => DropdownMenuItem(value: y, child: Text('$y')))
                      .toList(),
                  onChanged: (v) => setDlg(() => yr = v ?? yr),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Preview Bill'),
            ),
          ],
        ),
      ),
    );
    if (confirmed != true || !context.mounted) return;

    final pKey = DairyMath.periodKey(yr, mo);
    final cubit = context.read<AppCubit>();
    var inv = state.invoices.where(
      (i) => i.customerId == customer.id && i.periodKey == pKey,
    ).firstOrNull;

    inv ??= cubit.buildDraftForCustomer(customer, yr, mo);

    if (!context.mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (_) => WhatsAppBillSheet(
        customerId: customer.id,
        invoice: inv!,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final customer = state.customers
            .where((c) => c.id == widget.customerId)
            .firstOrNull;
        if (customer == null) {
          return const Center(child: Text('Customer not found.'));
        }

        final now = DateTime.now();
        final overview = BillingEngine.computeCustomerOverview(
          customer: customer,
          currentYear: now.year,
          currentMonth: now.month,
          deliveries: state.deliveries,
          invoices: state.invoices,
          adjustments: state.adjustments,
          payments: state.payments,
        );
        final range = _effectiveRange();

        final body = Column(
          children: [
            // Top KPI summary strip
            Container(
              width: double.infinity,
              color: AppColors.surface,
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    customer.name,
                                    style: Theme.of(context)
                                        .textTheme
                                        .titleLarge
                                        ?.copyWith(fontWeight: FontWeight.bold),
                                  ),
                                ),
                                if (customer.archived) ...[
                                  const SizedBox(width: 8),
                                  const Chip(label: Text('Archived')),
                                ],
                              ],
                            ),
                            Text(
                              [
                                if (customer.customerNumber.isNotEmpty)
                                  '#${customer.customerNumber}',
                                if (customer.route.isNotEmpty) customer.route,
                                if (customer.phone.isNotEmpty) customer.phone,
                              ].join(' • '),
                              style: const TextStyle(
                                color: AppColors.textSecondary,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      PopupMenuButton<String>(
                        onSelected: (action) async {
                          if (action == 'edit') {
                            await showDialog(
                              context: context,
                              builder: (_) =>
                                  CustomerFormDialog(existing: customer),
                            );
                          } else if (action == 'archive') {
                            await context.read<AppCubit>().archiveCustomer(
                                  customer.id,
                                  !customer.archived,
                                );
                          } else if (action == 'pdf') {
                            await _exportPdf(
                              state,
                              customer,
                              overview.totalOutstandingPaise,
                            );
                          } else if (action == 'csv') {
                            await _exportCsv(state, customer);
                          }
                        },
                        itemBuilder: (_) => [
                          const PopupMenuItem(
                            value: 'edit',
                            child: Text('Edit Customer'),
                          ),
                          PopupMenuItem(
                            value: 'archive',
                            child: Text(customer.archived
                                ? 'Restore Customer'
                                : 'Archive Customer'),
                          ),
                          const PopupMenuItem(
                            value: 'pdf',
                            child: Text('Export Statement PDF'),
                          ),
                          const PopupMenuItem(
                            value: 'csv',
                            child: Text('Export Statement CSV'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      _KpiPill(
                        label: 'This Month Usage',
                        value:
                            '${DairyMath.formatMlAsLitres(overview.currentMonthLitresMl)} (${DairyMath.formatPaise(overview.currentMonthChargesPaise)})',
                        color: AppColors.primary,
                      ),
                      _KpiPill(
                        label: 'Outstanding Balance',
                        value: DairyMath.formatPaise(
                            overview.totalOutstandingPaise),
                        color: overview.totalOutstandingPaise > 0
                            ? AppColors.overdue
                            : AppColors.paid,
                      ),
                      _KpiPill(
                        label: 'Last Payment',
                        value: overview.lastPayment == null
                            ? 'None yet'
                            : '${DairyMath.formatPaise(overview.lastPayment!.amountPaise)} on ${DairyMath.formatDateDisplay(overview.lastPayment!.paymentDate)}',
                        color: AppColors.secondary,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // Period selector bar
            Container(
              color: AppColors.surfaceVariant,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  SegmentedButton<_PeriodMode>(
                    segments: const [
                      ButtonSegment(value: _PeriodMode.month, label: Text('Month')),
                      ButtonSegment(value: _PeriodMode.year, label: Text('Year')),
                      ButtonSegment(value: _PeriodMode.custom, label: Text('Custom')),
                    ],
                    selected: {_periodMode},
                    onSelectionChanged: (s) =>
                        setState(() => _periodMode = s.first),
                  ),
                  if (_periodMode != _PeriodMode.custom)
                    DropdownButton<int>(
                      value: _selectedYear,
                      items: [now.year - 2, now.year - 1, now.year]
                          .map((y) =>
                              DropdownMenuItem(value: y, child: Text('$y')))
                          .toList(),
                      onChanged: (y) =>
                          setState(() => _selectedYear = y ?? _selectedYear),
                    ),
                  if (_periodMode == _PeriodMode.month)
                    DropdownButton<int>(
                      value: _selectedMonth,
                      items: List.generate(
                        12,
                        (i) => DropdownMenuItem(
                          value: i + 1,
                          child: Text(
                            DairyMath.formatShortMonthYear(_selectedYear, i + 1)
                                .split(' ')
                                .first,
                          ),
                        ),
                      ),
                      onChanged: (m) =>
                          setState(() => _selectedMonth = m ?? _selectedMonth),
                    ),
                  if (_periodMode == _PeriodMode.custom)
                    OutlinedButton.icon(
                      onPressed: () async {
                        final picked = await showDateRangePicker(
                          context: context,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 1)),
                          initialDateRange: DateTimeRange(
                            start: _customStart,
                            end: _customEnd,
                          ),
                        );
                        if (picked != null) {
                          setState(() {
                            _customStart = picked.start;
                            _customEnd = picked.end;
                          });
                        }
                      },
                      icon: const Icon(Icons.date_range, size: 18),
                      label: Text(
                        '${DairyMath.formatDateDisplay(_customStart)} – ${DairyMath.formatDateDisplay(_customEnd)}',
                      ),
                    ),
                  OutlinedButton.icon(
                    onPressed: () => _exportPdf(
                      state,
                      customer,
                      overview.totalOutstandingPaise,
                    ),
                    icon: const Icon(Icons.picture_as_pdf, size: 18),
                    label: const Text('PDF'),
                  ),
                  OutlinedButton.icon(
                    onPressed: () => _exportCsv(state, customer),
                    icon: const Icon(Icons.table_chart_outlined, size: 18),
                    label: const Text('CSV'),
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              tabs: [
                Tab(text: l10n.t('overview')),
                Tab(text: l10n.t('deliveries')),
                Tab(text: l10n.t('bills')),
                Tab(text: l10n.t('payments')),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _OverviewTab(
                    customer: customer,
                    state: state,
                    selectedYear: _selectedYear,
                  ),
                  _DeliveriesTab(
                    customer: customer,
                    state: state,
                    start: range.start,
                    end: range.end,
                  ),
                  _BillsTab(
                    customer: customer,
                    state: state,
                    onSendWhatsApp: () =>
                        _openWhatsAppMonthPicker(context, state, customer),
                  ),
                  _PaymentsTab(
                    customer: customer,
                    state: state,
                    start: range.start,
                    end: range.end,
                  ),
                ],
              ),
            ),
          ],
        );

        if (widget.embedded) return body;
        return Scaffold(
          appBar: AppBar(title: Text(customer.name)),
          body: body,
        );
      },
    );
  }
}

class _KpiPill extends StatelessWidget {
  const _KpiPill({
    required this.label,
    required this.value,
    required this.color,
  });

  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 11,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}

class _OverviewTab extends StatelessWidget {
  const _OverviewTab({
    required this.customer,
    required this.state,
    required this.selectedYear,
  });

  final Customer customer;
  final AppState state;
  final int selectedYear;

  @override
  Widget build(BuildContext context) {
    // 12-month Year View: monthly litres, milk charges, payments received, closing balance
    final rows = <Map<String, dynamic>>[];
    var runningClosing = 0;

    // Include opening adjustments before selectedYear
    for (final adj in state.adjustments) {
      if (!adj.reversed &&
          adj.customerId == customer.id &&
          adj.effectiveDate.year < selectedYear &&
          adj.kind != 'advance_credit') {
        runningClosing += adj.amountPaise;
      }
    }
    for (final d in state.deliveries) {
      final dt = DairyMath.parseDateKey(d.dateKey);
      if (d.customerId == customer.id &&
          d.status.isBillable &&
          dt.year < selectedYear) {
        runningClosing += d.lineChargePaise;
      }
    }
    for (final p in state.payments) {
      if (!p.reversed &&
          p.customerId == customer.id &&
          p.paymentDate.year < selectedYear) {
        runningClosing -= p.amountPaise;
      }
    }

    for (var m = 1; m <= 12; m++) {
      final pKey = DairyMath.periodKey(selectedYear, m);
      final moDeliveries = state.deliveries.where((d) =>
          d.customerId == customer.id &&
          d.periodKey == pKey &&
          d.status.isBillable);
      final litresMl = moDeliveries.fold<int>(0, (s, d) => s + d.quantityMl);
      final charges = moDeliveries.fold<int>(0, (s, d) => s + d.lineChargePaise);
      final adjMonth = state.adjustments
          .where((a) =>
              !a.reversed &&
              a.customerId == customer.id &&
              a.periodKey == pKey &&
              a.kind != 'advance_credit')
          .fold<int>(0, (s, a) => s + a.amountPaise);
      final paid = state.payments
          .where((p) =>
              !p.reversed &&
              p.customerId == customer.id &&
              p.paymentDate.year == selectedYear &&
              p.paymentDate.month == m)
          .fold<int>(0, (s, p) => s + p.amountPaise);
      runningClosing += charges + adjMonth - paid;
      rows.add({
        'month': DairyMath.formatShortMonthYear(selectedYear, m),
        'litres': litresMl,
        'charges': charges,
        'paid': paid,
        'closing': runningClosing,
      });
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Delivery Defaults & Details',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Schedule: ${customer.schedule.value.toUpperCase()} • Morning: ${DairyMath.formatMlAsLitres(customer.defaultMorningMl)} • Evening: ${DairyMath.formatMlAsLitres(customer.defaultEveningMl)}',
                ),
                Text(
                  'Rate: ${DairyMath.formatPaise(customer.pricePerLitrePaise)}/L • WhatsApp: ${customer.effectiveWhatsAppNumber.isEmpty ? 'Not saved' : customer.effectiveWhatsAppNumber}',
                ),
                if (customer.address.isNotEmpty)
                  Text('Address: ${customer.address}'),
                if (customer.notes.isNotEmpty) Text('Notes: ${customer.notes}'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$selectedYear Year View (12 Months)',
                  style: Theme.of(context)
                      .textTheme
                      .titleMedium
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: DataTable(
                    columns: const [
                      DataColumn(label: Text('Month')),
                      DataColumn(label: Text('Litres'), numeric: true),
                      DataColumn(label: Text('Charges'), numeric: true),
                      DataColumn(label: Text('Paid'), numeric: true),
                      DataColumn(label: Text('Closing Bal'), numeric: true),
                    ],
                    rows: rows
                        .map((r) => DataRow(cells: [
                              DataCell(Text(r['month'] as String)),
                              DataCell(Text(
                                  DairyMath.formatMlAsLitres(r['litres'] as int))),
                              DataCell(Text(
                                  DairyMath.formatPaise(r['charges'] as int))),
                              DataCell(
                                  Text(DairyMath.formatPaise(r['paid'] as int))),
                              DataCell(Text(
                                  DairyMath.formatPaise(r['closing'] as int))),
                            ]))
                        .toList(),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _DeliveriesTab extends StatelessWidget {
  const _DeliveriesTab({
    required this.customer,
    required this.state,
    required this.start,
    required this.end,
  });

  final Customer customer;
  final AppState state;
  final DateTime start;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final items = state.deliveries.where((d) {
      if (d.customerId != customer.id) return false;
      final dt = DairyMath.parseDateKey(d.dateKey);
      return !dt.isBefore(start) && !dt.isAfter(end);
    }).toList()
      ..sort((a, b) => b.dateKey.compareTo(a.dateKey));

    if (items.isEmpty) {
      return const EmptyStateView(
        icon: Icons.local_shipping_outlined,
        title: 'No Deliveries in Selected Period',
        subtitle: 'Change the month, year, or custom range above to see past deliveries.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, idx) {
        final d = items[idx];
        return Card(
          child: ListTile(
            title: Text(
              '${d.dateKey} • ${d.shift == MilkShift.morning ? 'Morning' : 'Evening'}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            subtitle: Text(
              '${DairyMath.formatMlAsLitres(d.quantityMl)} @ ${DairyMath.formatPaise(d.ratePerLitrePaise)}/L',
            ),
            trailing: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  DairyMath.formatPaise(d.lineChargePaise),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 4),
                StatusBadge.delivery(context, d.status),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _BillsTab extends StatelessWidget {
  const _BillsTab({
    required this.customer,
    required this.state,
    required this.onSendWhatsApp,
  });

  final Customer customer;
  final AppState state;
  final VoidCallback onSendWhatsApp;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final custInvoices = state.invoices
        .where((i) => i.customerId == customer.id)
        .toList()
      ..sort((a, b) => b.periodKey.compareTo(a.periodKey));

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(backgroundColor: AppColors.whatsapp),
              onPressed: onSendWhatsApp,
              icon: const Icon(Icons.chat),
              label: Text(l10n.sendBillOnWhatsApp),
            ),
          ),
        ),
        Expanded(
          child: custInvoices.isEmpty
              ? const EmptyStateView(
                  icon: Icons.receipt_long_outlined,
                  title: 'No Finalized Bills Yet',
                  subtitle:
                      'Finalize a monthly bill from the Billing tab, or tap Send Bill on WhatsApp above to preview.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.all(12),
                  itemCount: custInvoices.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 8),
                  itemBuilder: (context, idx) {
                    final inv = custInvoices[idx];
                    final live = BillingEngine.computeLiveSummary(
                      invoice: inv,
                      customer: customer,
                      allCustomerInvoices: custInvoices,
                      allCustomerAdjustments: state.adjustments,
                    );
                    return Card(
                      child: ListTile(
                        title: Text(
                          '${inv.periodKey} • ${inv.invoiceNumber}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text(
                          'Milk: ${DairyMath.formatPaise(inv.newMilkChargesPaise)} • Remaining on this bill: ${DairyMath.formatPaise(inv.remainingPaise)} • Live Payable: ${DairyMath.formatPaise(live.amountPayablePaise)}',
                        ),
                        trailing: Wrap(
                          spacing: 6,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            StatusBadge.invoice(
                                context, inv.effectiveStatus(DateTime.now())),
                            IconButton(
                              tooltip: l10n.sendBillOnWhatsApp,
                              icon: const Icon(Icons.chat, color: AppColors.whatsapp),
                              onPressed: () {
                                showModalBottomSheet<void>(
                                  context: context,
                                  isScrollControlled: true,
                                  useSafeArea: true,
                                  builder: (_) => WhatsAppBillSheet(
                                    customerId: customer.id,
                                    invoice: inv,
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        onTap: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) =>
                                  InvoiceDetailScreen(invoiceId: inv.id),
                            ),
                          );
                        },
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _PaymentsTab extends StatelessWidget {
  const _PaymentsTab({
    required this.customer,
    required this.state,
    required this.start,
    required this.end,
  });

  final Customer customer;
  final AppState state;
  final DateTime start;
  final DateTime end;

  @override
  Widget build(BuildContext context) {
    final items = state.payments
        .where((p) =>
            p.customerId == customer.id &&
            !p.paymentDate.isBefore(start) &&
            !p.paymentDate.isAfter(end))
        .toList()
      ..sort((a, b) => b.paymentDate.compareTo(a.paymentDate));

    if (items.isEmpty) {
      return const EmptyStateView(
        icon: Icons.payments_outlined,
        title: 'No Payments in Selected Period',
        subtitle: 'Payments recorded for this customer will appear here with receipts.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: items.length,
      separatorBuilder: (_, __) => const SizedBox(height: 6),
      itemBuilder: (context, idx) {
        final p = items[idx];
        return Card(
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor:
                  p.reversed ? AppColors.overdueBg : AppColors.paidBg,
              child: Icon(
                p.reversed ? Icons.undo : Icons.payments_outlined,
                color: p.reversed ? AppColors.overdue : AppColors.paid,
              ),
            ),
            title: Text(
              '${DairyMath.formatPaise(p.amountPaise)} • ${p.method.displayLabel}${p.reversed ? ' (REVERSED)' : ''}',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                decoration: p.reversed ? TextDecoration.lineThrough : null,
              ),
            ),
            subtitle: Text(
              '${DairyMath.formatDateDisplay(p.paymentDate)}${p.reference.isNotEmpty ? ' • Ref: ${p.reference}' : ''}${p.reversalReason != null ? '\nReversal: ${p.reversalReason}' : ''}',
            ),
          ),
        );
      },
    );
  }
}
