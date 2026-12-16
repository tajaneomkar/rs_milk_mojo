import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/utils/money.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/expense.dart';

IconData expenseIcon(ExpenseCategory c) {
  switch (c) {
    case ExpenseCategory.cattleFeed:
      return Icons.grass_rounded;
    case ExpenseCategory.fodder:
      return Icons.agriculture_rounded;
    case ExpenseCategory.medicine:
      return Icons.medication_rounded;
    case ExpenseCategory.doctor:
      return Icons.medical_services_rounded;
    case ExpenseCategory.vaccination:
      return Icons.vaccines_rounded;
    case ExpenseCategory.treatment:
      return Icons.healing_rounded;
    case ExpenseCategory.electricity:
      return Icons.bolt_rounded;
    case ExpenseCategory.water:
      return Icons.water_rounded;
    case ExpenseCategory.labour:
      return Icons.engineering_rounded;
    case ExpenseCategory.transport:
      return Icons.local_shipping_rounded;
    case ExpenseCategory.equipment:
      return Icons.build_rounded;
    case ExpenseCategory.maintenance:
      return Icons.handyman_rounded;
    case ExpenseCategory.groceries:
      return Icons.shopping_basket_rounded;
    case ExpenseCategory.education:
      return Icons.school_rounded;
    case ExpenseCategory.medical:
      return Icons.local_hospital_rounded;
    case ExpenseCategory.shopping:
      return Icons.shopping_bag_rounded;
    case ExpenseCategory.other:
      return Icons.more_horiz_rounded;
  }
}

/// One expense in a list: icon, category, note/cow, date and amount.
class ExpenseTile extends StatelessWidget {
  const ExpenseTile({
    super.key,
    required this.expense,
    this.cowName,
    this.onTap,
  });

  final Expense expense;
  final String? cowName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final household = expense.kind == ExpenseKind.household;
    final sub = [
      l.date(expense.date),
      if (cowName != null) cowName!,
      if (expense.note.trim().isNotEmpty) expense.note.trim(),
    ].join('  •  ');
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 4),
        child: Row(
          children: [
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: household ? AppColors.lavender : AppColors.primaryLight,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                expenseIcon(expense.category),
                color: household
                    ? AppColors.lavenderText
                    : AppColors.primaryDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    l.t(expense.category.l10nKey),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      fontSize: 15.5,
                    ),
                  ),
                  Text(
                    sub,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            Text(
              Money.format(expense.amountPaise),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 15.5,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
