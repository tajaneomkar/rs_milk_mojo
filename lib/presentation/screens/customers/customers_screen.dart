import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/services/billing_engine.dart';
import '../../../state/app_cubit.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/filter_chip_bar.dart';
import 'customer_detail_screen.dart';
import 'customer_form_dialog.dart';

class CustomersScreen extends StatefulWidget {
  const CustomersScreen({super.key});

  @override
  State<CustomersScreen> createState() => _CustomersScreenState();
}

class _CustomersScreenState extends State<CustomersScreen> {
  final _searchCtrl = TextEditingController();
  String _searchQuery = '';
  String? _selectedRoute;
  bool _showArchived = false;
  String? _selectedCustomerId;
  int _pageLimit = 25;

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  void _clearFilters() {
    setState(() {
      _searchCtrl.clear();
      _searchQuery = '';
      _selectedRoute = null;
      _showArchived = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final isWide = MediaQuery.sizeOf(context).width >= 900;

    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final routes = state.customers
            .map((c) => c.route.trim())
            .where((r) => r.isNotEmpty)
            .toSet()
            .toList()
          ..sort();

        final filtered = state.customers.where((c) {
          if (c.archived != _showArchived) return false;
          if (_selectedRoute != null && c.route != _selectedRoute) return false;
          if (_searchQuery.isNotEmpty) {
            final q = _searchQuery.toLowerCase();
            final match = c.name.toLowerCase().contains(q) ||
                c.customerNumber.toLowerCase().contains(q) ||
                c.phone.toLowerCase().contains(q) ||
                c.route.toLowerCase().contains(q);
            if (!match) return false;
          }
          return true;
        }).toList();

        final paged = filtered.take(_pageLimit).toList();
        final activeTags = <ActiveFilterTag>[
          if (_searchQuery.isNotEmpty)
            ActiveFilterTag(
              label: 'Search: $_searchQuery',
              onRemove: () => setState(() {
                _searchCtrl.clear();
                _searchQuery = '';
              }),
            ),
          if (_selectedRoute != null)
            ActiveFilterTag(
              label: 'Route: $_selectedRoute',
              onRemove: () => setState(() => _selectedRoute = null),
            ),
          if (_showArchived)
            ActiveFilterTag(
              label: 'Archived',
              onRemove: () => setState(() => _showArchived = false),
            ),
        ];

        final now = DateTime.now();

        final listPane = Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 6),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchCtrl,
                          decoration: InputDecoration(
                            hintText: l10n.t('search_customers'),
                            prefixIcon: const Icon(Icons.search),
                            suffixIcon: _searchQuery.isNotEmpty
                                ? IconButton(
                                    icon: const Icon(Icons.clear),
                                    onPressed: () => setState(() {
                                      _searchCtrl.clear();
                                      _searchQuery = '';
                                    }),
                                  )
                                : null,
                          ),
                          onChanged: (v) =>
                              setState(() => _searchQuery = v.trim()),
                        ),
                      ),
                      const SizedBox(width: 8),
                      SizedBox(
                        height: 48,
                        child: FilledButton.icon(
                          onPressed: () async {
                            final created = await showDialog(
                              context: context,
                              builder: (_) => const CustomerFormDialog(),
                            );
                            if (created != null && isWide) {
                              setState(() => _selectedCustomerId = created.id);
                            }
                          },
                          icon: const Icon(Icons.person_add),
                          label: Text(l10n.addCustomer),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            label: Text(l10n.t('active_customers')),
                          ),
                          ButtonSegment(
                            value: true,
                            label: Text(l10n.t('archived_customers')),
                          ),
                        ],
                        selected: {_showArchived},
                        onSelectionChanged: (s) =>
                            setState(() => _showArchived = s.first),
                      ),
                      const SizedBox(width: 10),
                      if (routes.isNotEmpty)
                        Expanded(
                          child: DropdownButtonFormField<String?>(
                            value: _selectedRoute,
                            decoration: const InputDecoration(
                              labelText: 'Route',
                              contentPadding: EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                            ),
                            items: [
                              const DropdownMenuItem(
                                value: null,
                                child: Text('All Routes'),
                              ),
                              ...routes.map((r) =>
                                  DropdownMenuItem(value: r, child: Text(r))),
                            ],
                            onChanged: (v) =>
                                setState(() => _selectedRoute = v),
                          ),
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
            Expanded(
              child: paged.isEmpty
                  ? EmptyStateView(
                      icon: Icons.people_outline,
                      title: _showArchived
                          ? 'No Archived Customers'
                          : 'No Customers Found',
                      subtitle: _showArchived
                          ? 'Archived customers are hidden from daily deliveries while keeping their full history.'
                          : 'Add your first milk customer to start tracking daily deliveries and monthly bills.',
                      actionLabel: _showArchived ? null : l10n.addCustomer,
                      onAction: _showArchived
                          ? null
                          : () => showDialog(
                                context: context,
                                builder: (_) => const CustomerFormDialog(),
                              ),
                    )
                  : ListView.separated(
                      padding: const EdgeInsets.fromLTRB(12, 4, 12, 80),
                      itemCount:
                          paged.length + (filtered.length > paged.length ? 1 : 0),
                      separatorBuilder: (_, __) => const SizedBox(height: 6),
                      itemBuilder: (context, idx) {
                        if (idx == paged.length) {
                          return Center(
                            child: OutlinedButton(
                              onPressed: () =>
                                  setState(() => _pageLimit += 25),
                              child: Text(
                                  'Load More (${filtered.length - paged.length} remaining)'),
                            ),
                          );
                        }
                        final c = paged[idx];
                        final overview = BillingEngine.computeCustomerOverview(
                          customer: c,
                          currentYear: now.year,
                          currentMonth: now.month,
                          deliveries: state.deliveries,
                          invoices: state.invoices,
                          adjustments: state.adjustments,
                          payments: state.payments,
                        );
                        final selected = isWide && _selectedCustomerId == c.id;
                        return Card(
                          color: selected
                              ? AppColors.primaryContainer.withValues(alpha: 0.45)
                              : null,
                          child: ListTile(
                            minVerticalPadding: 10,
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primaryContainer,
                              child: Text(
                                c.name.isEmpty ? '?' : c.name[0].toUpperCase(),
                                style: const TextStyle(
                                  color: AppColors.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            title: Text(
                              c.name,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            subtitle: Text(
                              [
                                if (c.route.isNotEmpty) c.route,
                                'AM ${DairyMath.formatMlAsLitres(c.defaultMorningMl)} / PM ${DairyMath.formatMlAsLitres(c.defaultEveningMl)}',
                                '${DairyMath.formatPaise(c.pricePerLitrePaise)}/L',
                              ].join(' • '),
                            ),
                            trailing: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  DairyMath.formatPaise(
                                      overview.totalOutstandingPaise),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: overview.totalOutstandingPaise > 0
                                        ? AppColors.overdue
                                        : AppColors.paid,
                                  ),
                                ),
                                const Text(
                                  'Due',
                                  style: TextStyle(
                                    fontSize: 11,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ],
                            ),
                            onTap: () {
                              if (isWide) {
                                setState(() => _selectedCustomerId = c.id);
                              } else {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) =>
                                        CustomerDetailScreen(customerId: c.id),
                                  ),
                                );
                              }
                            },
                          ),
                        );
                      },
                    ),
            ),
          ],
        );

        if (!isWide) return listPane;

        final activeSelection = _selectedCustomerId ??
            (paged.isNotEmpty ? paged.first.id : null);

        return Row(
          children: [
            SizedBox(width: 400, child: listPane),
            const VerticalDivider(width: 1),
            Expanded(
              child: activeSelection == null
                  ? const EmptyStateView(
                      icon: Icons.person_search_outlined,
                      title: 'Select a Customer',
                      subtitle:
                          'Choose a customer on the left to inspect 12+ months of deliveries, bills, and payments.',
                    )
                  : CustomerDetailScreen(
                      key: ValueKey(activeSelection),
                      customerId: activeSelection,
                      embedded: true,
                    ),
            ),
          ],
        );
      },
    );
  }
}
