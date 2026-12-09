import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';

class ActiveFilterTag {
  const ActiveFilterTag({required this.label, required this.onRemove});
  final String label;
  final VoidCallback onRemove;
}

class FilterChipBar extends StatelessWidget {
  const FilterChipBar({
    super.key,
    required this.activeTags,
    required this.onClearAll,
  });

  final List<ActiveFilterTag> activeTags;
  final VoidCallback onClearAll;

  @override
  Widget build(BuildContext context) {
    if (activeTags.isEmpty) return const SizedBox.shrink();
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          for (final tag in activeTags)
            InputChip(
              label: Text(tag.label),
              onDeleted: tag.onRemove,
              backgroundColor: AppColors.primaryContainer,
              labelStyle: const TextStyle(
                color: AppColors.onPrimaryContainer,
                fontWeight: FontWeight.w600,
                fontSize: 12,
              ),
            ),
          TextButton.icon(
            onPressed: onClearAll,
            icon: const Icon(Icons.filter_alt_off, size: 18),
            label: Text(l10n.clearFilters),
          ),
        ],
      ),
    );
  }
}
