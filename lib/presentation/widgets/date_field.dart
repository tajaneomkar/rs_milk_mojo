import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';

/// Tappable date box that opens a calendar. Future dates are blocked by
/// default ([last] = today).
class DateField extends StatelessWidget {
  const DateField({
    super.key,
    required this.label,
    required this.value,
    required this.onChanged,
    DateTime? first,
    this.last,
    this.helper,
  }) : _first = first;

  final String label;
  final DateTime value;
  final ValueChanged<DateTime> onChanged;
  final DateTime? _first;
  final DateTime? last;
  final String? helper;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final isToday = Dates.dateOnly(value) == Dates.today();
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => _pick(context),
      child: InputDecorator(
        decoration: InputDecoration(
          labelText: label,
          helperText: helper,
          helperMaxLines: 3,
          prefixIcon: const Icon(
            Icons.event_rounded,
            color: AppColors.primaryDark,
          ),
          suffixIcon: const Icon(Icons.arrow_drop_down_rounded),
        ),
        child: Text(
          isToday ? '${l.date(value)}  •  ${l.t('today')}' : l.date(value),
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(fontSize: 16),
        ),
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final lastDate = last ?? Dates.today();
    final firstDate = _first ?? DateTime(2015);
    var initial = value;
    if (initial.isAfter(lastDate)) initial = lastDate;
    if (initial.isBefore(firstDate)) initial = firstDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: firstDate,
      lastDate: lastDate,
    );
    if (picked != null) onChanged(Dates.dateOnly(picked));
  }
}
