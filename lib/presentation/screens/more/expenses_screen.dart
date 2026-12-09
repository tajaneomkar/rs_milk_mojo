import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/l10n/app_localizations.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/expense.dart';
import '../../../state/app_cubit.dart';
import '../../widgets/empty_state_view.dart';

class ExpensesScreen extends StatefulWidget {
  const ExpensesScreen({super.key});

  @override
  State<ExpensesScreen> createState() => _ExpensesScreenState();
}

class _ExpensesScreenState extends State<ExpensesScreen> {
  Future<void> _addExpense(BuildContext context) async {
    final amountCtrl = TextEditingController();
    final notesCtrl = TextEditingController();
    var category = ExpenseCategory.feed;
    var date = DateTime.now();
    Uint8List? receiptBytes;
    String? receiptName;

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: const Text('Add Farm Expense'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                    labelText: 'Amount (₹) *',
                    prefixText: '₹ ',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<ExpenseCategory>(
                  value: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                  items: ExpenseCategory.values
                      .map((c) => DropdownMenuItem(
                            value: c,
                            child: Text(c.displayLabel),
                          ))
                      .toList(),
                  onChanged: (v) =>
                      setDlg(() => category = v ?? ExpenseCategory.feed),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('Date: ${DairyMath.formatDateDisplay(date)}'),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: date,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 7)),
                        );
                        if (picked != null) setDlg(() => date = picked);
                      },
                      child: const Text('Change'),
                    ),
                  ],
                ),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
                  maxLines: 2,
                ),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: () async {
                    final res = await FilePicker.platform.pickFiles(
                      withData: true,
                    );
                    if (res != null &&
                        res.files.isNotEmpty &&
                        res.files.first.bytes != null) {
                      setDlg(() {
                        receiptBytes = res.files.first.bytes;
                        receiptName = res.files.first.name;
                      });
                    }
                  },
                  icon: const Icon(Icons.receipt_outlined),
                  label: Text(receiptName == null
                      ? 'Attach Receipt (optional)'
                      : 'Attached: $receiptName'),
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
              child: const Text('Save Expense'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && context.mounted) {
      final paise = DairyMath.parseRupeesToPaise(amountCtrl.text);
      if (paise == null || paise <= 0) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Enter a valid expense amount.')),
        );
      } else {
        final cubit = context.read<AppCubit>();
        await cubit.saveExpense(
          Expense(
            id: 'exp_${const Uuid().v4().substring(0, 8)}',
            farmId: cubit.state.activeFarm!.id,
            amountPaise: paise,
            expenseDate: date,
            category: category,
            notes: notesCtrl.text.trim(),
            recordedByUid: cubit.state.user!.uid,
            createdAt: DateTime.now(),
          ),
          receiptBytes: receiptBytes,
          receiptFileName: receiptName,
        );
      }
    }
    amountCtrl.dispose();
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final expenses = state.expenses;
        final totalPaise = expenses.fold<int>(0, (s, e) => s + e.amountPaise);

        return Scaffold(
          appBar: AppBar(title: Text(l10n.t('expenses'))),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _addExpense(context),
            icon: const Icon(Icons.add),
            label: const Text('Add Expense'),
          ),
          body: Column(
            children: [
              Container(
                width: double.infinity,
                color: AppColors.surface,
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text(
                      'Total Recorded Expenses',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    Text(
                      DairyMath.formatPaise(totalPaise),
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 18,
                        color: AppColors.partial,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: expenses.isEmpty
                    ? EmptyStateView(
                        icon: Icons.shopping_bag_outlined,
                        title: 'No Expenses Yet',
                        subtitle:
                            'Track feed, veterinary care, labour, transport, and equipment costs.',
                        actionLabel: 'Add Expense',
                        onAction: () => _addExpense(context),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(12, 10, 12, 80),
                        itemCount: expenses.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 6),
                        itemBuilder: (context, idx) {
                          final e = expenses[idx];
                          return Card(
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: AppColors.partialBg,
                                child: const Icon(
                                  Icons.receipt_long,
                                  color: AppColors.partial,
                                ),
                              ),
                              title: Text(
                                e.category.displayLabel,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${DairyMath.formatDateDisplay(e.expenseDate)}${e.notes.isNotEmpty ? ' • ${e.notes}' : ''}${e.receiptUrl != null ? ' • Receipt attached' : ''}',
                              ),
                              trailing: Text(
                                DairyMath.formatPaise(e.amountPaise),
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}
