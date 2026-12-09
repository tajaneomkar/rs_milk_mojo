import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:share_plus/share_plus.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/services/pdf_export_service.dart';
import '../../../state/app_cubit.dart';
import '../../widgets/filter_chip_bar.dart';

enum _ReportPeriod { month, year, custom }

class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  _ReportPeriod _period = _ReportPeriod.month;
  late int _year;
  late int _month;
  late DateTime _customStart;
  late DateTime _customEnd;
  String? _customerIdFilter;
  String? _routeFilter;
  String? _cowIdFilter;
  InvoiceStatus? _paymentStatusFilter;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _year = now.year;
    _month = now.month;
    _customStart = DateTime(now.year, now.month, 1);
    _customEnd = now;
  }

  ({DateTime start, DateTime end}) _range() {
    switch (_period) {
      case _ReportPeriod.month:
        final days = DairyMath.daysInMonth(_year, _month);
        return (
          start: DateTime(_year, _month, 1),
          end: DateTime(_year, _month, days, 23, 59, 59),
        );
      case _ReportPeriod.year:
        return (
          start: DateTime(_year, 1, 1),
          end: DateTime(_year, 12, 31, 23, 59, 59),
        );
      case _ReportPeriod.custom:
        return (
          start: DateTime(_customStart.year, _customStart.month, _customStart.day),
          end: DateTime(_customEnd.year, _customEnd.month, _customEnd.day, 23, 59, 59),
        );
    }
  }

  void _clearFilters() {
    setState(() {
      _customerIdFilter = null;
      _routeFilter = null;
      _cowIdFilter = null;
      _paymentStatusFilter = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final now = DateTime.now();
    final r = _range();

    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final custMap = {for (final c in state.customers) c.id: c};
        final routes = state.customers
            .map((c) => c.route.trim())
            .where((x) => x.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        // Filter productions
        final prodFiltered = state.productions.where((p) {
          final dt = DairyMath.parseDateKey(p.dateKey);
          if (dt.isBefore(r.start) || dt.isAfter(r.end)) return false;
          if (_cowIdFilter != null && p.cowId != _cowIdFilter) return false;
          return true;
        }).toList();
        final totalProducedMl =
            prodFiltered.fold<int>(0, (s, p) => s + p.quantityMl);

        // Filter deliveries
        final delivFiltered = state.deliveries.where((d) {
          final dt = DairyMath.parseDateKey(d.dateKey);
          if (!d.status.isBillable || dt.isBefore(r.start) || dt.isAfter(r.end)) {
            return false;
          }
          if (_customerIdFilter != null && d.customerId != _customerIdFilter) {
            return false;
          }
          if (_routeFilter != null &&
              custMap[d.customerId]?.route != _routeFilter) {
            return false;
          }
          return true;
        }).toList();

        final customerSales = <String, ({int ml, int paise})>{};
        for (final d in delivFiltered) {
          final cur = customerSales[d.customerId] ?? (ml: 0, paise: 0);
          customerSales[d.customerId] = (
            ml: cur.ml + d.quantityMl,
            paise: cur.paise + d.lineChargePaise,
          );
        }

        // Filter invoices
        final invFiltered = state.invoices.where((inv) {
          if (inv.status == InvoiceStatus.draft) return false;
          final parsed = DairyMath.parsePeriodKey(inv.periodKey);
          final invDate = DateTime(parsed.year, parsed.month, 15);
          if (invDate.isBefore(DateTime(r.start.year, r.start.month, 1)) ||
              invDate.isAfter(r.end)) {
            return false;
          }
          if (_customerIdFilter != null && inv.customerId != _customerIdFilter) {
            return false;
          }
          if (_routeFilter != null &&
              custMap[inv.customerId]?.route != _routeFilter) {
            return false;
          }
          if (_paymentStatusFilter != null &&
              inv.effectiveStatus(now) != _paymentStatusFilter) {
            return false;
          }
          return true;
        }).toList();

        final invTotalPaise =
            invFiltered.fold<int>(0, (s, i) => s + i.netCurrentChargesPaise);
        final invOutstandingPaise =
            invFiltered.fold<int>(0, (s, i) => s + i.remainingPaise);

        // Filter payments
        final payFiltered = state.payments.where((p) {
          if (p.reversed ||
              p.paymentDate.isBefore(r.start) ||
              p.paymentDate.isAfter(r.end)) {
            return false;
          }
          if (_customerIdFilter != null && p.customerId != _customerIdFilter) {
            return false;
          }
          if (_routeFilter != null &&
              custMap[p.customerId]?.route != _routeFilter) {
            return false;
          }
          return true;
        }).toList();
        final cashCollectedPaise =
            payFiltered.fold<int>(0, (s, p) => s + p.amountPaise);

        // Expenses by category
        final expFiltered = state.expenses
            .where((e) =>
                !e.expenseDate.isBefore(r.start) && !e.expenseDate.isAfter(r.end))
            .toList();
        final expByCategory = <ExpenseCategory, int>{};
        for (final e in expFiltered) {
          expByCategory[e.category] =
              (expByCategory[e.category] ?? 0) + e.amountPaise;
        }
        final totalExpensesPaise =
            expFiltered.fold<int>(0, (s, e) => s + e.amountPaise);
        final cashFlowPaise = cashCollectedPaise - totalExpensesPaise;

        final activeTags = <ActiveFilterTag>[
          if (_customerIdFilter != null)
            ActiveFilterTag(
              label:
                  'Customer: ${custMap[_customerIdFilter]?.name ?? _customerIdFilter}',
              onRemove: () => setState(() => _customerIdFilter = null),
            ),
          if (_routeFilter != null)
            ActiveFilterTag(
              label: 'Route: $_routeFilter',
              onRemove: () => setState(() => _routeFilter = null),
            ),
          if (_cowIdFilter != null)
            ActiveFilterTag(
              label:
                  'Cow: ${state.cows.where((c) => c.id == _cowIdFilter).map((c) => c.name).firstOrNull ?? _cowIdFilter}',
              onRemove: () => setState(() => _cowIdFilter = null),
            ),
          if (_paymentStatusFilter != null)
            ActiveFilterTag(
              label: 'Status: ${_paymentStatusFilter!.value}',
              onRemove: () => setState(() => _paymentStatusFilter = null),
            ),
        ];

        return Scaffold(
          appBar: AppBar(
            title: Text(l10n.t('reports')),
            actions: [
              IconButton(
                tooltip: 'Export Filtered CSV',
                icon: const Icon(Icons.download),
                onPressed: () async {
                  final csv = PdfExportService.buildFarmReportCsv(
                    startDate: r.start,
                    endDate: r.end,
                    deliveries: delivFiltered,
                    payments: payFiltered,
                    expenses: expFiltered,
                    customerNames: {
                      for (final c in state.customers) c.id: c.name,
                    },
                  );
                  await Share.shareXFiles([
                    XFile.fromData(
                      utf8.encode(csv),
                      mimeType: 'text/csv',
                      name: 'dairy_ledger_report.csv',
                    ),
                  ], text: 'Dairy Ledger Filtered Report CSV');
                },
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(14),
            children: [
              // Filter Controls
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          SegmentedButton<_ReportPeriod>(
                            segments: const [
                              ButtonSegment(
                                  value: _ReportPeriod.month,
                                  label: Text('Month')),
                              ButtonSegment(
                                  value: _ReportPeriod.year,
                                  label: Text('Year')),
                              ButtonSegment(
                                  value: _ReportPeriod.custom,
                                  label: Text('Custom')),
                            ],
                            selected: {_period},
                            onSelectionChanged: (s) =>
                                setState(() => _period = s.first),
                          ),
                          if (_period != _ReportPeriod.custom)
                            DropdownButton<int>(
                              value: _year,
                              items: [now.year - 2, now.year - 1, now.year]
                                  .map((y) => DropdownMenuItem(
                                      value: y, child: Text('$y')))
                                  .toList(),
                              onChanged: (y) =>
                                  setState(() => _year = y ?? _year),
                            ),
                          if (_period == _ReportPeriod.month)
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
                              onChanged: (m) =>
                                  setState(() => _month = m ?? _month),
                            ),
                          if (_period == _ReportPeriod.custom)
                            OutlinedButton.icon(
                              onPressed: () async {
                                final picked = await showDateRangePicker(
                                  context: context,
                                  firstDate: DateTime(2020),
                                  lastDate:
                                      DateTime.now().add(const Duration(days: 1)),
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
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 8,
                        children: [
                          DropdownButton<String?>(
                            value: _customerIdFilter,
                            hint: const Text('All Customers'),
                            items: [
                              const DropdownMenuItem(
                                  value: null, child: Text('All Customers')),
                              ...state.customers.map((c) => DropdownMenuItem(
                                  value: c.id, child: Text(c.name))),
                            ],
                            onChanged: (v) =>
                                setState(() => _customerIdFilter = v),
                          ),
                          if (routes.isNotEmpty)
                            DropdownButton<String?>(
                              value: _routeFilter,
                              hint: const Text('All Routes'),
                              items: [
                                const DropdownMenuItem(
                                    value: null, child: Text('All Routes')),
                                ...routes.map((rt) =>
                                    DropdownMenuItem(value: rt, child: Text(rt))),
                              ],
                              onChanged: (v) =>
                                  setState(() => _routeFilter = v),
                            ),
                          DropdownButton<String?>(
                            value: _cowIdFilter,
                            hint: const Text('All Cows'),
                            items: [
                              const DropdownMenuItem(
                                  value: null, child: Text('All Cows')),
                              ...state.cows.map((cow) => DropdownMenuItem(
                                  value: cow.id,
                                  child: Text('${cow.earTag} ${cow.name}'))),
                            ],
                            onChanged: (v) => setState(() => _cowIdFilter = v),
                          ),
                          DropdownButton<InvoiceStatus?>(
                            value: _paymentStatusFilter,
                            hint: const Text('All Bill Statuses'),
                            items: [
                              const DropdownMenuItem(
                                  value: null, child: Text('All Bill Statuses')),
                              ...InvoiceStatus.values
                                  .where((s) => s != InvoiceStatus.draft)
                                  .map((st) => DropdownMenuItem(
                                      value: st, child: Text(st.value))),
                            ],
                            onChanged: (v) =>
                                setState(() => _paymentStatusFilter = v),
                          ),
                        ],
                      ),
                      FilterChipBar(
                        activeTags: activeTags,
                        onClearAll: _clearFilters,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              // Cash Flow Summary Card
              Card(
                color: AppColors.primaryContainer.withValues(alpha: 0.45),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cash Flow & Billing Summary',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                      const SizedBox(height: 8),
                      _row('Milk Produced',
                          DairyMath.formatMlAsLitres(totalProducedMl)),
                      _row('Billed Invoice Totals',
                          DairyMath.formatPaise(invTotalPaise)),
                      _row('Invoice Outstanding',
                          DairyMath.formatPaise(invOutstandingPaise)),
                      _row('Cash Collected (Payments Received)',
                          DairyMath.formatPaise(cashCollectedPaise)),
                      _row('Expenses',
                          DairyMath.formatPaise(totalExpensesPaise)),
                      const Divider(),
                      _row(
                        l10n.t('cash_flow'),
                        DairyMath.formatPaise(cashFlowPaise),
                        bold: true,
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Expense Totals by Category',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (expByCategory.isEmpty)
                        const Text('No expenses in selected period.')
                      else
                        for (final entry in expByCategory.entries)
                          _row(entry.key.displayLabel,
                              DairyMath.formatPaise(entry.value)),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 10),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Customer-wise Deliveries & Sales',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (customerSales.isEmpty)
                        const Text('No confirmed deliveries in selected period.')
                      else
                        for (final entry in customerSales.entries)
                          _row(
                            custMap[entry.key]?.name ?? entry.key,
                            '${DairyMath.formatMlAsLitres(entry.value.ml)} • ${DairyMath.formatPaise(entry.value.paise)}',
                          ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _row(String k, String v, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Text(
              k,
              style: TextStyle(
                fontWeight: bold ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            v,
            style: TextStyle(
              fontWeight: bold ? FontWeight.bold : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
