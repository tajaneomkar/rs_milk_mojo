import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/utils/dates.dart';

/// "‹  December 2026  ›" selector. Never goes past [max] (default: this
/// month) or before [min], so empty past months and future months are not
/// offered.
class MonthSelector extends StatelessWidget {
  const MonthSelector({
    super.key,
    required this.month,
    required this.onChanged,
    required this.min,
    this.max,
  });

  final Month month;
  final Month min;
  final Month? max;
  final ValueChanged<Month> onChanged;

  Month get _max => max ?? Month.current();

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final canPrev = month.isAfter(min);
    final canNext = month.isBefore(_max);
    final isCurrent = month == Month.current();
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Row(
        children: [
          IconButton(
            tooltip: l.t('previous_month'),
            onPressed: canPrev ? () => onChanged(month.previous) : null,
            icon: const Icon(Icons.chevron_left_rounded, size: 28),
          ),
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              onTap: (canPrev || canNext) ? () => _pick(context) : null,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(
                          Icons.calendar_month_rounded,
                          size: 20,
                          color: AppColors.primaryDark,
                        ),
                        const SizedBox(width: 8),
                        Flexible(
                          child: Text(
                            l.monthYear(month),
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    if (isCurrent)
                      Text(
                        l.t('this_month'),
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: l.t('next_month'),
            onPressed: canNext ? () => onChanged(month.next) : null,
            icon: const Icon(Icons.chevron_right_rounded, size: 28),
          ),
        ],
      ),
    );
  }

  Future<void> _pick(BuildContext context) async {
    final months = <Month>[];
    for (var m = _max; !m.isBefore(min); m = m.previous) {
      months.add(m);
      if (months.length > 120) break;
    }
    final picked = await showModalBottomSheet<Month>(
      context: context,
      isScrollControlled: true,
      constraints: BoxConstraints(
        maxHeight: MediaQuery.sizeOf(context).height * 0.7,
        maxWidth: 560,
      ),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                ctx.tr('pick_month'),
                style: Theme.of(ctx).textTheme.titleMedium,
              ),
            ),
            Flexible(
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: months.length,
                itemBuilder: (_, i) {
                  final m = months[i];
                  final selected = m == month;
                  return ListTile(
                    title: Text(ctx.l10n.monthYear(m)),
                    trailing: selected
                        ? const Icon(
                            Icons.check_rounded,
                            color: AppColors.primaryDark,
                          )
                        : null,
                    selected: selected,
                    selectedColor: AppColors.textPrimary,
                    selectedTileColor: AppColors.primaryLight,
                    onTap: () => Navigator.pop(ctx, m),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
    if (picked != null && picked != month) onChanged(picked);
  }
}
