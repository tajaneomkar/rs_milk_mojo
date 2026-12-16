import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/dates.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/customer.dart';
import '../../../domain/models/enums.dart';
import '../../../state/farm_cubit.dart';
import '../../widgets/async_button.dart';
import '../../widgets/common.dart';
import '../../widgets/feedback.dart';
import '../../widgets/quantity_stepper.dart';
import '../customers/customer_form_screen.dart';

/// Daily milk entry for one date and shift.
///
/// Every row has its own [ValueNotifier], so tapping + or − on one customer
/// only rebuilds that row and the total line, never the whole list.
class MilkEntryScreen extends StatefulWidget {
  const MilkEntryScreen({super.key});

  @override
  State<MilkEntryScreen> createState() => _MilkEntryScreenState();
}

class _MilkEntryScreenState extends State<MilkEntryScreen> {
  late DateTime _date;
  late Shift _shift;
  final _search = TextEditingController();
  String _query = '';

  /// Round being shown ("date_shift"); rows are reset when it changes.
  String? _roundKey;
  final Map<String, ValueNotifier<int>> _qty = {};
  final Map<String, int> _lastNonZero = {};
  Set<String> _saved = {};
  final _totalMl = ValueNotifier<int>(0);

  bool _loading = false;
  Object? _loadError;

  @override
  void initState() {
    super.initState();
    _date = Dates.today();
    _shift = context.read<FarmCubit>().farm.shift.defaultShift(DateTime.now());
    _ensureMonth();
  }

  @override
  void dispose() {
    _search.dispose();
    _disposeRows();
    _totalMl.dispose();
    super.dispose();
  }

  void _disposeRows() {
    for (final n in _qty.values) {
      n.dispose();
    }
    _qty.clear();
    _lastNonZero.clear();
  }

  String get _dateKey => Dates.key(_date);

  Future<void> _ensureMonth() async {
    final cubit = context.read<FarmCubit>();
    final month = Month.of(_date);
    if (cubit.isMilkMonthLoaded(month)) {
      if (_loadError != null) setState(() => _loadError = null);
      return;
    }
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      await cubit.loadMilkMonth(month);
    } catch (e) {
      if (mounted) setState(() => _loadError = e);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _setDate(DateTime d) {
    final today = Dates.today();
    if (d.isAfter(today)) d = today;
    setState(() => _date = Dates.dateOnly(d));
    _ensureMonth();
  }

  Future<void> _pickDate() async {
    final first = context.read<FarmCubit>().firstMonth.firstDay;
    final picked = await showDatePicker(
      context: context,
      initialDate: _date.isBefore(first) ? first : _date,
      firstDate: first,
      lastDate: Dates.today(),
    );
    if (picked != null && mounted) _setDate(picked);
  }

  void _recomputeTotal() {
    var t = 0;
    for (final n in _qty.values) {
      t += n.value;
    }
    _totalMl.value = t;
  }

  /// Creates/keeps one notifier per customer in the round. Values the farmer
  /// already changed are kept; new rows start from the saved value or the
  /// customer's usual quantity.
  void _syncRows(List<Customer> round) {
    final cubit = context.read<FarmCubit>();
    final key = '${_dateKey}_${_shift.name}';
    final saved = cubit.milkDay(_dateKey, _shift)?.entries ?? const {};
    if (_roundKey != key) {
      _disposeRows();
      _roundKey = key;
    }
    final ids = round.map((c) => c.id).toSet();
    for (final id in _qty.keys.where((id) => !ids.contains(id)).toList()) {
      _qty.remove(id)!.dispose();
    }
    for (final c in round) {
      if (_qty.containsKey(c.id)) continue;
      final ml = saved[c.id]?.ml ?? c.quantityMl;
      _qty[c.id] = ValueNotifier<int>(ml)..addListener(_recomputeTotal);
      _lastNonZero[c.id] = ml > 0 ? ml : c.quantityMl;
    }
    _saved = saved.keys.toSet();
    _recomputeTotal();
  }

  Future<void> _save(List<Customer> round) async {
    final l = context.l10n;
    final quantities = {for (final c in round) c.id: _qty[c.id]!.value};
    final total = quantities.values.fold<int>(0, (s, v) => s + v);
    final past = _date != Dates.today();
    final message = [
      l.t('milk_confirm_msg', {
        'count': round.length,
        'litres': Money.litres(total),
      }),
      if (past) l.t('milk_confirm_past', {'date': l.date(_date)}),
    ].join('\n\n');
    final ok = await confirmAction(
      context,
      title: l.t('milk_confirm_title'),
      message: message,
      confirmLabel: l.t('save'),
    );
    if (!ok || !mounted) return;
    await context.read<FarmCubit>().saveMilk(_dateKey, _shift, quantities);
    if (!mounted) return;
    setState(() => _saved = quantities.keys.toSet());
    showSuccess(context, context.tr('milk_saved'));
  }

  Future<void> _customQty(Customer c) async {
    final n = _qty[c.id];
    if (n == null) return;
    final ml = await showDialog<int>(
      context: context,
      builder: (_) => _CustomQtyDialog(name: c.name, initialMl: n.value),
    );
    if (ml != null && mounted && _qty[c.id] == n) {
      n.value = ml;
      if (ml > 0) _lastNonZero[c.id] = ml;
    }
  }

  void _toggleNoMilk(Customer c) {
    final n = _qty[c.id];
    if (n == null) return;
    if (n.value > 0) {
      _lastNonZero[c.id] = n.value;
      n.value = 0;
    } else {
      n.value = _lastNonZero[c.id] ?? c.quantityMl;
    }
  }

  void _addCustomer() {
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const CustomerFormScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: AppBar(title: Text(l.t('milk_title'))),
      body: BlocBuilder<FarmCubit, FarmState>(
        builder: (context, _) {
          final cubit = context.read<FarmCubit>();
          if (cubit.customers.isEmpty) {
            return EmptyState(
              icon: Icons.water_drop_outlined,
              title: l.t('milk_no_customers'),
              message: l.t('milk_no_customers_msg'),
              actionLabel: l.t('qa_add_customer'),
              onAction: _addCustomer,
            );
          }
          final header = _Header(
            date: _date,
            shift: _shift,
            firstDate: cubit.firstMonth.firstDay,
            onPickDate: _pickDate,
            onDate: _setDate,
            onShift: (s) => setState(() => _shift = s),
          );
          Widget content;
          List<Customer> round = const [];
          if (_loadError != null) {
            content = ErrorView(
              message: errorMessage(context, _loadError!),
              onRetry: _ensureMonth,
            );
          } else if (_loading || !cubit.isMilkMonthLoaded(Month.of(_date))) {
            content = const LoadingView();
          } else {
            round = cubit.customersForRound(_dateKey, _shift);
            _syncRows(round);
            content = round.isEmpty
                ? EmptyState(
                    icon: Icons.event_busy_rounded,
                    title: l.t('milk_none_round'),
                    message: l.t('milk_none_round_msg'),
                  )
                : _list(round);
          }
          return PageBody(
            child: Column(
              children: [
                header,
                if (round.isNotEmpty) _searchBox(),
                Expanded(child: content),
                if (round.isNotEmpty) _bottomBar(round),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _searchBox() {
    final pad = pagePadding(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(pad.left, 0, pad.right, 8),
      child: TextField(
        controller: _search,
        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          isDense: true,
          hintText: context.tr('milk_search'),
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _query.isEmpty
              ? null
              : IconButton(
                  tooltip: context.tr('close'),
                  icon: const Icon(Icons.close_rounded),
                  onPressed: () {
                    _search.clear();
                    setState(() => _query = '');
                  },
                ),
        ),
      ),
    );
  }

  Widget _list(List<Customer> round) {
    final visible = _query.isEmpty
        ? round
        : round
              .where(
                (c) =>
                    c.name.toLowerCase().contains(_query) ||
                    c.phone.contains(_query),
              )
              .toList();
    final pad = pagePadding(context, top: 0, bottom: 16);
    if (visible.isEmpty) {
      return Center(
        child: Text(
          context.tr('cust_no_match'),
          style: const TextStyle(color: AppColors.textSecondary),
        ),
      );
    }
    return ListView.builder(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      padding: pad,
      itemCount: visible.length,
      itemBuilder: (context, i) {
        final c = visible[i];
        return Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: _MilkRow(
            key: ValueKey(c.id),
            customer: c,
            qty: _qty[c.id]!,
            saved: _saved.contains(c.id),
            onCustom: () => _customQty(c),
            onToggleNoMilk: () => _toggleNoMilk(c),
          ),
        );
      },
    );
  }

  Widget _bottomBar(List<Customer> round) {
    final l = context.l10n;
    final pad = pagePadding(context);
    return Material(
      color: AppColors.card,
      elevation: 6,
      shadowColor: const Color(0x332D2926),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(pad.left, 10, pad.right, 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ValueListenableBuilder<int>(
                valueListenable: _totalMl,
                builder: (_, total, _) => Text(
                  l.t('milk_summary', {
                    'count': round.length,
                    'litres': Money.litres(total),
                  }),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 15,
                  ),
                ),
              ),
              const SizedBox(height: 8),
              AsyncButton(
                label: l.t('milk_save'),
                icon: Icons.save_rounded,
                expand: true,
                onPressed: () => _save(round),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({
    required this.date,
    required this.shift,
    required this.firstDate,
    required this.onPickDate,
    required this.onDate,
    required this.onShift,
  });

  final DateTime date;
  final Shift shift;
  final DateTime firstDate;
  final VoidCallback onPickDate;
  final ValueChanged<DateTime> onDate;
  final ValueChanged<Shift> onShift;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final today = Dates.today();
    final isToday = date == today;
    final canPrev = date.isAfter(firstDate);
    final pad = pagePadding(context, top: 4, bottom: 8);
    return Padding(
      padding: pad,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            decoration: BoxDecoration(
              color: isToday ? AppColors.card : AppColors.warningBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                IconButton(
                  tooltip: l.t('milk_change_date'),
                  onPressed: canPrev
                      ? () => onDate(
                          DateTime(date.year, date.month, date.day - 1),
                        )
                      : null,
                  icon: const Icon(Icons.chevron_left_rounded, size: 28),
                ),
                Expanded(
                  child: InkWell(
                    onTap: onPickDate,
                    borderRadius: BorderRadius.circular(10),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(
                                Icons.event_rounded,
                                size: 20,
                                color: AppColors.primaryDark,
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  l.date(date),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Text(
                            isToday ? l.t('today') : l.weekday(date),
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: l.t('milk_change_date'),
                  onPressed: isToday
                      ? null
                      : () => onDate(
                          DateTime(date.year, date.month, date.day + 1),
                        ),
                  icon: const Icon(Icons.chevron_right_rounded, size: 28),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          SegmentedButton<Shift>(
            showSelectedIcon: false,
            segments: [
              ButtonSegment(
                value: Shift.morning,
                icon: const Icon(Icons.wb_sunny_outlined),
                label: Text(l.t('morning'), overflow: TextOverflow.ellipsis),
              ),
              ButtonSegment(
                value: Shift.evening,
                icon: const Icon(Icons.nights_stay_outlined),
                label: Text(l.t('evening'), overflow: TextOverflow.ellipsis),
              ),
            ],
            selected: {shift},
            onSelectionChanged: (s) => onShift(s.first),
          ),
        ],
      ),
    );
  }
}

class _MilkRow extends StatelessWidget {
  const _MilkRow({
    super.key,
    required this.customer,
    required this.qty,
    required this.saved,
    required this.onCustom,
    required this.onToggleNoMilk,
  });

  final Customer customer;
  final ValueNotifier<int> qty;
  final bool saved;
  final VoidCallback onCustom;
  final VoidCallback onToggleNoMilk;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(12, 10, 6, 6),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    customer.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 16,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                if (!customer.active) ...[
                  TagChip(
                    label: l.t('milk_stopped_tag'),
                    color: AppColors.errorBg,
                    textColor: AppColors.error,
                  ),
                  const SizedBox(width: 4),
                ],
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: saved
                      ? TagChip(
                          label: l.t('milk_saved_tag'),
                          icon: Icons.check_circle_rounded,
                          color: AppColors.successBg,
                          textColor: AppColors.success,
                        )
                      : TagChip(
                          label: l.t('milk_suggested'),
                          icon: Icons.lightbulb_outline_rounded,
                          color: AppColors.lavender,
                          textColor: AppColors.lavenderText,
                        ),
                ),
              ],
            ),
            ValueListenableBuilder<int>(
              valueListenable: qty,
              builder: (context, ml, _) {
                final none = ml == 0;
                return Row(
                  children: [
                    Flexible(
                      child: TextButton.icon(
                        onPressed: onToggleNoMilk,
                        style: TextButton.styleFrom(
                          foregroundColor: none
                              ? AppColors.error
                              : AppColors.textSecondary,
                          padding: const EdgeInsets.symmetric(horizontal: 6),
                        ),
                        icon: Icon(
                          none
                              ? Icons.block_rounded
                              : Icons.do_not_disturb_alt_outlined,
                          size: 20,
                        ),
                        label: Text(
                          l.t('milk_no_milk'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                    const Spacer(),
                    QuantityStepper(
                      ml: ml,
                      highlight: saved,
                      onChanged: (v) => qty.value = v,
                      onTapValue: onCustom,
                      decreaseTooltip: l.t('milk_less'),
                      increaseTooltip: l.t('milk_more'),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CustomQtyDialog extends StatefulWidget {
  const _CustomQtyDialog({required this.name, required this.initialMl});

  final String name;
  final int initialMl;

  @override
  State<_CustomQtyDialog> createState() => _CustomQtyDialogState();
}

class _CustomQtyDialogState extends State<_CustomQtyDialog> {
  late final TextEditingController _c = TextEditingController(
    text: Money.litresInput(widget.initialMl),
  );
  String? _error;

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  void _ok() {
    final ml = Money.parseLitres(_c.text);
    if (ml == null || ml > 50000) {
      setState(() => _error = context.tr('v_qty'));
      return;
    }
    Navigator.pop(context, ml);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return AlertDialog(
      title: Text(l.t('milk_custom_title')),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.name, maxLines: 2, overflow: TextOverflow.ellipsis),
            const SizedBox(height: 12),
            TextField(
              controller: _c,
              autofocus: true,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              onSubmitted: (_) => _ok(),
              decoration: InputDecoration(
                labelText: l.t('cust_custom_litres'),
                suffixText: l.t('litre_short'),
                errorText: _error,
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(l.t('cancel')),
        ),
        FilledButton(onPressed: _ok, child: Text(l.t('done'))),
      ],
    );
  }
}
