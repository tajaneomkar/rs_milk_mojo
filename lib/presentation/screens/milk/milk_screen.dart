import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/cow.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/customer_delivery.dart';
import '../../../domain/models/enums.dart';
import '../../../state/app_cubit.dart';
import '../../widgets/empty_state_view.dart';
import '../../widgets/filter_chip_bar.dart';
import '../../widgets/status_badge.dart';
import 'cow_detail_screen.dart';

class MilkScreen extends StatefulWidget {
  const MilkScreen({super.key, this.initialTab = 0});

  final int initialTab;

  @override
  State<MilkScreen> createState() => _MilkScreenState();
}

class _MilkScreenState extends State<MilkScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  DateTime _selectedDate = DateTime.now();
  MilkShift _selectedShift = MilkShift.morning;
  String? _routeFilter;

  // Draft buffers for batch editing before saving
  final Map<String, CustomerDelivery> _deliveryDrafts = {};
  final Map<String, TextEditingController> _cowYieldControllers = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: 2,
      vsync: this,
      initialIndex: widget.initialTab,
    );
    if (DateTime.now().hour >= 14) {
      _selectedShift = MilkShift.evening;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    for (final c in _cowYieldControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  String get _dateKey => DairyMath.dateKey(_selectedDate);

  void _resetLocalBuffers() {
    _deliveryDrafts.clear();
    for (final c in _cowYieldControllers.values) {
      c.dispose();
    }
    _cowYieldControllers.clear();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime.now().add(const Duration(days: 7)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = picked;
        _resetLocalBuffers();
      });
    }
  }

  Future<void> _showAddCowDialog(BuildContext context) async {
    final tagCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final breedCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var status = CowStatus.lactating;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Register Cow'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: tagCtrl,
                  decoration: const InputDecoration(labelText: 'Unique Ear Tag *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Cow Name *'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: breedCtrl,
                  decoration:
                      const InputDecoration(labelText: 'Breed (optional)'),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<CowStatus>(
                  value: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: CowStatus.values
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.displayLabel),
                          ))
                      .toList(),
                  onChanged: (v) => setDlg(() => status = v ?? CowStatus.lactating),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.of(ctx).pop(true),
              child: const Text('Save Cow'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && context.mounted) {
      final cubit = context.read<AppCubit>();
      final farm = cubit.state.activeFarm!;
      await cubit.saveCow(Cow(
        id: 'cow_${const Uuid().v4().substring(0, 8)}',
        farmId: farm.id,
        earTag: tagCtrl.text.trim(),
        name: nameCtrl.text.trim(),
        breed: breedCtrl.text.trim(),
        status: status,
        notes: notesCtrl.text.trim(),
        createdAt: DateTime.now(),
      ));
    }
    tagCtrl.dispose();
    nameCtrl.dispose();
    breedCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final farm = state.activeFarm;
        if (farm == null) return const SizedBox.shrink();

        return Column(
          children: [
            // Shared Date & Shift Picker Header
            Container(
              color: AppColors.surface,
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
              child: Wrap(
                spacing: 10,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today, size: 18),
                    label: Text(DairyMath.formatDateDisplay(_selectedDate)),
                  ),
                  SegmentedButton<MilkShift>(
                    segments: [
                      ButtonSegment(
                        value: MilkShift.morning,
                        icon: const Icon(Icons.wb_sunny_outlined, size: 18),
                        label: Text(l10n.morning),
                      ),
                      ButtonSegment(
                        value: MilkShift.evening,
                        icon: const Icon(Icons.nights_stay_outlined, size: 18),
                        label: Text(l10n.evening),
                      ),
                    ],
                    selected: {_selectedShift},
                    onSelectionChanged: (s) {
                      setState(() {
                        _selectedShift = s.first;
                        _resetLocalBuffers();
                      });
                    },
                  ),
                ],
              ),
            ),
            TabBar(
              controller: _tabController,
              tabs: [
                Tab(
                  icon: const Icon(Icons.local_shipping_outlined),
                  text: l10n.t('daily_deliveries'),
                ),
                Tab(
                  icon: const Icon(Icons.pets_outlined),
                  text: l10n.t('herd_yield'),
                ),
              ],
            ),
            Expanded(
              child: TabBarView(
                controller: _tabController,
                children: [
                  _buildDeliveriesTab(context, state),
                  _buildProductionTab(context, state),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildDeliveriesTab(BuildContext context, AppState state) {
    final l10n = AppLocalizations.of(context);
    final farm = state.activeFarm!;
    final uid = state.user!.uid;

    final activeCustomers = state.customers
        .where((c) => !c.archived && c.schedule.includesShift(_selectedShift))
        .toList();

    final routes = activeCustomers
        .map((c) => c.route.trim())
        .where((r) => r.isNotEmpty)
        .toSet()
        .toList()
      ..sort();

    final visibleCustomers = activeCustomers
        .where((c) => _routeFilter == null || c.route == _routeFilter)
        .toList();

    // Index existing saved deliveries for date & shift
    final savedMap = <String, CustomerDelivery>{};
    for (final d in state.deliveries) {
      if (d.dateKey == _dateKey && d.shift == _selectedShift) {
        savedMap[d.customerId] = d;
      }
    }

    // Build effective rows merging saved state with unsaved draft edits
    CustomerDelivery rowFor(Customer c) {
      if (_deliveryDrafts.containsKey(c.id)) {
        return _deliveryDrafts[c.id]!;
      }
      if (savedMap.containsKey(c.id)) {
        return savedMap[c.id]!;
      }
      final expected = c.defaultQuantityForShift(_selectedShift);
      return CustomerDelivery(
        id: CustomerDelivery.makeId(c.id, _dateKey, _selectedShift),
        farmId: farm.id,
        customerId: c.id,
        dateKey: _dateKey,
        shift: _selectedShift,
        expectedMl: expected,
        quantityMl: expected,
        ratePerLitrePaise: c.pricePerLitrePaise,
        status: DeliveryStatus.draft,
        recordedByUid: uid,
        updatedAt: DateTime.now(),
      );
    }

    void populateDraftsFromPreviousDay() {
      final prevKey =
          DairyMath.dateKey(_selectedDate.subtract(const Duration(days: 1)));
      final prevMap = <String, CustomerDelivery>{};
      for (final d in state.deliveries) {
        if (d.dateKey == prevKey && d.shift == _selectedShift) {
          prevMap[d.customerId] = d;
        }
      }
      setState(() {
        for (final c in visibleCustomers) {
          final existing = savedMap[c.id];
          if (existing != null && existing.isLockedByBilling) continue;
          final prev = prevMap[c.id];
          final qty = prev != null
              ? prev.quantityMl
              : c.defaultQuantityForShift(_selectedShift);
          _deliveryDrafts[c.id] = CustomerDelivery(
            id: CustomerDelivery.makeId(c.id, _dateKey, _selectedShift),
            farmId: farm.id,
            customerId: c.id,
            dateKey: _dateKey,
            shift: _selectedShift,
            expectedMl: c.defaultQuantityForShift(_selectedShift),
            quantityMl: qty,
            ratePerLitrePaise: c.pricePerLitrePaise,
            status: DeliveryStatus.draft,
            recordedByUid: uid,
            updatedAt: DateTime.now(),
          );
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
              'Loaded draft from previous day. Review quantities and confirm to bill.'),
        ),
      );
    }

    Future<void> saveAll({required bool confirmDelivered}) async {
      final toSave = <CustomerDelivery>[];
      for (final c in visibleCustomers) {
        final row = rowFor(c);
        if (row.isLockedByBilling) continue;
        final nextStatus = confirmDelivered && row.status == DeliveryStatus.draft
            ? DeliveryStatus.delivered
            : row.status;
        toSave.add(row.copyWith(status: nextStatus));
      }
      if (toSave.isEmpty) return;
      final ok = await context.read<AppCubit>().saveDeliveriesBatch(toSave);
      if (ok && mounted) {
        setState(() => _deliveryDrafts.clear());
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(confirmDelivered
                ? 'Saved & confirmed ${toSave.length} deliveries.'
                : 'Saved ${toSave.length} delivery drafts.'),
          ),
        );
      }
    }

    Future<void> editSingleDelivery(Customer c, CustomerDelivery current) async {
      if (current.isLockedByBilling) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
                'Already billed. Use the Invoice Correction workflow to edit.'),
          ),
        );
        return;
      }
      final qtyCtrl = TextEditingController(
          text: DairyMath.mlToInputString(current.quantityMl));
      final rateCtrl = TextEditingController(
          text: DairyMath.paiseToInputString(current.ratePerLitrePaise));
      var status = current.status;

      final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
          builder: (ctx, setDlg) => AlertDialog(
            title: Text('${c.name} — ${_selectedShift.value.toUpperCase()}'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'Expected Default: ${DairyMath.formatMlAsLitres(current.expectedMl)}',
                  style: const TextStyle(color: AppColors.textSecondary),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<DeliveryStatus>(
                  value: status,
                  decoration: const InputDecoration(labelText: 'Status'),
                  items: DeliveryStatus.values
                      .map((s) => DropdownMenuItem(
                            value: s,
                            child: Text(s.value.toUpperCase()),
                          ))
                      .toList(),
                  onChanged: (v) =>
                      setDlg(() => status = v ?? DeliveryStatus.delivered),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: qtyCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration:
                      const InputDecoration(labelText: 'Actual Quantity (L)'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: rateCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Price for This Delivery (₹/L)',
                    prefixText: '₹ ',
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
                child: const Text('Update'),
              ),
            ],
          ),
        ),
      );

      if (saved == true) {
        final newMl = DairyMath.parseLitresToMl(qtyCtrl.text) ?? current.quantityMl;
        final newRate = DairyMath.parseRupeesToPaise(rateCtrl.text) ??
            current.ratePerLitrePaise;
        setState(() {
          _deliveryDrafts[c.id] = current.copyWith(
            quantityMl: status.isBillable || status == DeliveryStatus.draft
                ? newMl
                : 0,
            ratePerLitrePaise: newRate,
            status: status,
          );
        });
      }
      qtyCtrl.dispose();
      rateCtrl.dispose();
    }

    // Calculate summary totals (expected vs confirmed)
    var expectedTotalMl = 0;
    var confirmedTotalMl = 0;
    var confirmedCount = 0;
    for (final c in visibleCustomers) {
      final r = rowFor(c);
      expectedTotalMl += r.expectedMl;
      if (r.status == DeliveryStatus.delivered) {
        confirmedTotalMl += r.quantityMl;
        confirmedCount++;
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 4),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  Chip(
                    label: Text(
                      'Expected: ${DairyMath.formatMlAsLitres(expectedTotalMl)}',
                    ),
                  ),
                  Chip(
                    backgroundColor: AppColors.paidBg,
                    label: Text(
                      'Confirmed ($confirmedCount/${visibleCustomers.length}): ${DairyMath.formatMlAsLitres(confirmedTotalMl)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AppColors.paid,
                      ),
                    ),
                  ),
                  if (routes.isNotEmpty)
                    DropdownButton<String?>(
                      value: _routeFilter,
                      hint: const Text('All Routes'),
                      items: [
                        const DropdownMenuItem(
                          value: null,
                          child: Text('All Routes'),
                        ),
                        ...routes.map((r) =>
                            DropdownMenuItem(value: r, child: Text(r))),
                      ],
                      onChanged: (v) => setState(() => _routeFilter = v),
                    ),
                  OutlinedButton.icon(
                    onPressed: visibleCustomers.isEmpty
                        ? null
                        : populateDraftsFromPreviousDay,
                    icon: const Icon(Icons.copy_all_outlined, size: 18),
                    label: const Text('Copy Prev Day (Draft)'),
                  ),
                ],
              ),
              if (_routeFilter != null)
                FilterChipBar(
                  activeTags: [
                    ActiveFilterTag(
                      label: 'Route: $_routeFilter',
                      onRemove: () => setState(() => _routeFilter = null),
                    ),
                  ],
                  onClearAll: () => setState(() => _routeFilter = null),
                ),
              const SizedBox(height: 6),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: visibleCustomers.isEmpty
                        ? null
                        : () => saveAll(confirmDelivered: false),
                    icon: const Icon(Icons.save_outlined),
                    label: Text(l10n.saveDeliveries),
                  ),
                  FilledButton.icon(
                    onPressed: visibleCustomers.isEmpty
                        ? null
                        : () => saveAll(confirmDelivered: true),
                    icon: const Icon(Icons.check_circle_outline),
                    label: Text(l10n.t('confirm_deliveries')),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: visibleCustomers.isEmpty
              ? const EmptyStateView(
                  icon: Icons.local_shipping_outlined,
                  title: 'No Scheduled Customers',
                  subtitle:
                      'Add customers with this shift schedule or clear route filters.',
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 80),
                  itemCount: visibleCustomers.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final c = visibleCustomers[idx];
                    final row = rowFor(c);
                    return Card(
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
                                        c.name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15,
                                        ),
                                      ),
                                      Text(
                                        'Expected: ${DairyMath.formatMlAsLitres(row.expectedMl)} • Actual: ${DairyMath.formatMlAsLitres(row.quantityMl)} @ ${DairyMath.formatPaise(row.ratePerLitrePaise)}/L',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                StatusBadge.delivery(context, row.status),
                                if (row.syncState != SyncRecordState.synced) ...[
                                  const SizedBox(width: 6),
                                  StatusBadge.sync(context, row.syncState),
                                ],
                              ],
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                for (final st in const [
                                  DeliveryStatus.delivered,
                                  DeliveryStatus.skipped,
                                  DeliveryStatus.paused,
                                  DeliveryStatus.missed,
                                ])
                                  ChoiceChip(
                                    label: Text(st.value.toUpperCase()),
                                    selected: row.status == st,
                                    onSelected: row.isLockedByBilling
                                        ? null
                                        : (_) {
                                            setState(() {
                                              _deliveryDrafts[c.id] = row.copyWith(
                                                status: st,
                                                quantityMl: st.isBillable
                                                    ? (row.quantityMl > 0
                                                        ? row.quantityMl
                                                        : row.expectedMl)
                                                    : 0,
                                              );
                                            });
                                          },
                                  ),
                                ActionChip(
                                  avatar: const Icon(Icons.edit, size: 16),
                                  label: const Text('Adjust Qty / Rate'),
                                  onPressed: () => editSingleDelivery(c, row),
                                ),
                              ],
                            ),
                            if (row.syncError != null)
                              Padding(
                                padding: const EdgeInsets.only(top: 6),
                                child: Text(
                                  row.syncError!,
                                  style: const TextStyle(
                                    color: AppColors.overdue,
                                    fontSize: 12,
                                  ),
                                ),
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
  }

  Widget _buildProductionTab(BuildContext context, AppState state) {
    final farm = state.activeFarm!;
    final uid = state.user!.uid;
    final cows = state.cows;

    final existingMap = <String, MilkProductionEntry>{};
    for (final p in state.productions) {
      if (p.dateKey == _dateKey && p.shift == _selectedShift) {
        existingMap[p.cowId] = p;
      }
    }

    TextEditingController ctrlForCow(Cow cow) {
      return _cowYieldControllers.putIfAbsent(cow.id, () {
        final existing = existingMap[cow.id];
        return TextEditingController(
          text: existing != null
              ? DairyMath.mlToInputString(existing.quantityMl)
              : '',
        );
      });
    }

    var totalDayMl = 0;
    var totalShiftMl = 0;
    for (final p in state.productions) {
      if (p.dateKey == _dateKey) {
        totalDayMl += p.quantityMl;
        if (p.shift == _selectedShift) totalShiftMl += p.quantityMl;
      }
    }

    Future<void> saveShiftBatch() async {
      final entries = <MilkProductionEntry>[];
      for (final cow in cows) {
        final raw = _cowYieldControllers[cow.id]?.text.trim() ?? '';
        if (raw.isEmpty) continue;
        final ml = DairyMath.parseLitresToMl(raw);
        if (ml == null || ml < 0) continue;
        entries.add(MilkProductionEntry(
          id: MilkProductionEntry.makeId(cow.id, _dateKey, _selectedShift),
          farmId: farm.id,
          cowId: cow.id,
          dateKey: _dateKey,
          shift: _selectedShift,
          quantityMl: ml,
          recordedByUid: uid,
          updatedAt: DateTime.now(),
        ));
      }
      if (entries.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Enter at least one cow yield in litres.')),
        );
        return;
      }
      final ok = await context.read<AppCubit>().saveProductionBatch(entries);
      if (ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Saved ${entries.length} cow yields for $_dateKey (${_selectedShift.value}).',
            ),
          ),
        );
      }
    }

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 6),
          child: Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              Chip(
                backgroundColor: AppColors.primaryContainer,
                label: Text(
                  'Shift Total: ${DairyMath.formatMlAsLitres(totalShiftMl)}',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Chip(
                label: Text(
                  'Day Total (AM+PM): ${DairyMath.formatMlAsLitres(totalDayMl)}',
                ),
              ),
              OutlinedButton.icon(
                onPressed: () => _showAddCowDialog(context),
                icon: const Icon(Icons.add),
                label: const Text('Register Cow'),
              ),
              FilledButton.icon(
                onPressed: cows.isEmpty ? null : saveShiftBatch,
                icon: const Icon(Icons.save),
                label: const Text('Save Herd Shift'),
              ),
            ],
          ),
        ),
        Expanded(
          child: cows.isEmpty
              ? EmptyStateView(
                  icon: Icons.pets_outlined,
                  title: 'No Cows Registered',
                  subtitle:
                      'Register your herd with unique ear tags to record morning and evening milk yields.',
                  actionLabel: 'Register Cow',
                  onAction: () => _showAddCowDialog(context),
                )
              : ListView.separated(
                  padding: const EdgeInsets.fromLTRB(12, 6, 12, 80),
                  itemCount: cows.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 6),
                  itemBuilder: (context, idx) {
                    final cow = cows[idx];
                    final existing = existingMap[cow.id];
                    final ctrl = ctrlForCow(cow);
                    return Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: AppColors.primaryContainer,
                          child: Text(
                            cow.earTag.length > 3
                                ? cow.earTag.substring(cow.earTag.length - 3)
                                : cow.earTag,
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: AppColors.primary,
                            ),
                          ),
                        ),
                        title: Row(
                          children: [
                            Expanded(
                              child: Text(
                                '${cow.name} (${cow.earTag})',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                            if (existing != null &&
                                existing.syncState != SyncRecordState.synced)
                              StatusBadge.sync(context, existing.syncState),
                          ],
                        ),
                        subtitle: Text(
                          '${cow.breed.isEmpty ? 'Dairy Cow' : cow.breed} • ${cow.status.displayLabel}',
                        ),
                        trailing: SizedBox(
                          width: 130,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Expanded(
                                child: TextField(
                                  controller: ctrl,
                                  keyboardType:
                                      const TextInputType.numberWithOptions(
                                          decimal: true),
                                  decoration: const InputDecoration(
                                    labelText: 'Litres',
                                    isDense: true,
                                  ),
                                ),
                              ),
                              IconButton(
                                tooltip: 'History & Herd Events',
                                icon: const Icon(Icons.chevron_right),
                                onPressed: () {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          CowDetailScreen(cowId: cow.id),
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
