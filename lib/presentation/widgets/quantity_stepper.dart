import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../core/utils/money.dart';

/// − / quantity / + control for milk in millilitres.
class QuantityStepper extends StatelessWidget {
  const QuantityStepper({
    super.key,
    required this.ml,
    required this.onChanged,
    this.step = 250,
    this.min = 0,
    this.max = 50000,
    this.onTapValue,
    this.highlight = false,
    this.decreaseTooltip,
    this.increaseTooltip,
  });

  final int ml;
  final ValueChanged<int> onChanged;
  final int step;
  final int min;
  final int max;

  /// Called when the quantity itself is tapped (e.g. to type a custom value).
  final VoidCallback? onTapValue;

  /// Shows the value with a stronger look (e.g. already saved).
  final bool highlight;
  final String? decreaseTooltip;
  final String? increaseTooltip;

  @override
  Widget build(BuildContext context) {
    final zero = ml == 0;
    return Container(
      decoration: BoxDecoration(
        color: AppColors.card,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          _btn(
            Icons.remove_rounded,
            ml > min ? () => onChanged((ml - step).clamp(min, max)) : null,
            decreaseTooltip,
          ),
          InkWell(
            onTap: onTapValue,
            borderRadius: BorderRadius.circular(8),
            child: Container(
              constraints: const BoxConstraints(minWidth: 58, minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 4),
              decoration: BoxDecoration(
                color: zero
                    ? AppColors.background
                    : (highlight
                          ? AppColors.primaryLight
                          : AppColors.secondary),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                Money.litres(ml),
                maxLines: 1,
                style: TextStyle(
                  fontSize: 15.5,
                  fontWeight: FontWeight.w700,
                  color: zero ? AppColors.textSecondary : AppColors.textPrimary,
                ),
              ),
            ),
          ),
          _btn(
            Icons.add_rounded,
            ml < max ? () => onChanged((ml + step).clamp(min, max)) : null,
            increaseTooltip,
          ),
        ],
      ),
    );
  }

  Widget _btn(IconData icon, VoidCallback? onTap, String? tooltip) =>
      IconButton(
        onPressed: onTap,
        tooltip: tooltip,
        icon: Icon(icon),
        color: AppColors.primaryDark,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        padding: EdgeInsets.zero,
      );
}
