import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:uuid/uuid.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/dairy_math.dart';
import '../../../domain/models/cow.dart';
import '../../../domain/models/enums.dart';
import '../../../state/app_cubit.dart';

class CowDetailScreen extends StatefulWidget {
  const CowDetailScreen({super.key, required this.cowId});

  final String cowId;

  @override
  State<CowDetailScreen> createState() => _CowDetailScreenState();
}

class _CowDetailScreenState extends State<CowDetailScreen> {
  Future<void> _addHerdEvent(BuildContext context, Cow cow) async {
    var type = HerdEventType.healthCheck;
    var eventDate = DateTime.now();
    DateTime? followUpDate = DateTime.now().add(const Duration(days: 14));
    final notesCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDlg) => AlertDialog(
          title: Text('Add Herd Event — ${cow.name}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<HerdEventType>(
                  value: type,
                  decoration: const InputDecoration(labelText: 'Event Type'),
                  items: HerdEventType.values
                      .map((t) => DropdownMenuItem(
                            value: t,
                            child: Text(t.displayLabel),
                          ))
                      .toList(),
                  onChanged: (v) =>
                      setDlg(() => type = v ?? HerdEventType.healthCheck),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Text('Date: ${DairyMath.formatDateDisplay(eventDate)}'),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: eventDate,
                          firstDate: DateTime(2020),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) setDlg(() => eventDate = picked);
                      },
                      child: const Text('Change'),
                    ),
                  ],
                ),
                Row(
                  children: [
                    Text(
                      followUpDate == null
                          ? 'Follow-up: None'
                          : 'Follow-up: ${DairyMath.formatDateDisplay(followUpDate!)}',
                    ),
                    const Spacer(),
                    TextButton(
                      onPressed: () async {
                        final picked = await showDatePicker(
                          context: ctx,
                          initialDate: followUpDate ?? DateTime.now(),
                          firstDate: DateTime.now(),
                          lastDate: DateTime.now().add(const Duration(days: 365)),
                        );
                        if (picked != null) {
                          setDlg(() => followUpDate = picked);
                        }
                      },
                      child: const Text('Set'),
                    ),
                  ],
                ),
                TextField(
                  controller: notesCtrl,
                  decoration: const InputDecoration(labelText: 'Notes'),
                  maxLines: 2,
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
              child: const Text('Save Event'),
            ),
          ],
        ),
      ),
    );

    if (ok == true && context.mounted) {
      final cubit = context.read<AppCubit>();
      await cubit.saveHerdEvent(HerdEvent(
        id: 'he_${const Uuid().v4().substring(0, 8)}',
        farmId: cow.farmId,
        cowId: cow.id,
        type: type,
        eventDate: eventDate,
        followUpDate: followUpDate,
        notes: notesCtrl.text.trim(),
        createdByUid: cubit.state.user!.uid,
        createdAt: DateTime.now(),
      ));
    }
    notesCtrl.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<AppCubit, AppState>(
      builder: (context, state) {
        final cow = state.cows.where((c) => c.id == widget.cowId).firstOrNull;
        if (cow == null) {
          return const Scaffold(body: Center(child: Text('Cow not found')));
        }

        final entries = state.productions
            .where((p) => p.cowId == cow.id)
            .toList()
          ..sort((a, b) => b.dateKey.compareTo(a.dateKey));

        final events = state.herdEvents
            .where((e) => e.cowId == cow.id)
            .toList()
          ..sort((a, b) => b.eventDate.compareTo(a.eventDate));

        // Monthly yield totals
        final byMonth = <String, int>{};
        for (final e in entries) {
          final pKey = e.dateKey.substring(0, 7);
          byMonth[pKey] = (byMonth[pKey] ?? 0) + e.quantityMl;
        }
        final monthKeys = byMonth.keys.toList()..sort((a, b) => b.compareTo(a));

        return Scaffold(
          appBar: AppBar(title: Text('${cow.earTag} • ${cow.name}')),
          floatingActionButton: FloatingActionButton.extended(
            onPressed: () => _addHerdEvent(context, cow),
            icon: const Icon(Icons.event_note),
            label: const Text('Add Herd Event'),
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${cow.name} (${cow.earTag})',
                        style: Theme.of(context)
                            .textTheme
                            .titleLarge
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Breed: ${cow.breed.isEmpty ? 'Not specified' : cow.breed} • Status: ${cow.status.displayLabel}',
                      ),
                      if (cow.notes.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text('Notes: ${cow.notes}'),
                      ],
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Monthly Production Trends',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (monthKeys.isEmpty)
                        const Text('No yield entries recorded yet.')
                      else
                        for (final mk in monthKeys)
                          Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(mk,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w600)),
                                Text(
                                  DairyMath.formatMlAsLitres(byMonth[mk]!),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.primary,
                                  ),
                                ),
                              ],
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Herd Events & Follow-ups',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (events.isEmpty)
                        const Text('No herd events recorded.')
                      else
                        for (final ev in events)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              ev.completed
                                  ? Icons.check_circle
                                  : Icons.event_available,
                              color: ev.completed
                                  ? AppColors.paid
                                  : AppColors.partial,
                            ),
                            title: Text(
                              '${ev.type.displayLabel} • ${DairyMath.formatDateDisplay(ev.eventDate)}',
                            ),
                            subtitle: Text(
                              [
                                if (ev.followUpDate != null)
                                  'Follow-up: ${DairyMath.formatDateDisplay(ev.followUpDate!)}',
                                if (ev.notes.isNotEmpty) ev.notes,
                              ].join(' • '),
                            ),
                            trailing: IconButton(
                              icon: Icon(ev.completed
                                  ? Icons.undo
                                  : Icons.check_outlined),
                              onPressed: () {
                                context.read<AppCubit>().saveHerdEvent(
                                      ev.copyWith(completed: !ev.completed),
                                    );
                              },
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recent Daily Yields',
                        style: Theme.of(context)
                            .textTheme
                            .titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 8),
                      if (entries.isEmpty)
                        const Text('No yields recorded.')
                      else
                        for (final e in entries.take(30))
                          ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(
                              '${e.dateKey} • ${e.shift == MilkShift.morning ? 'Morning' : 'Evening'}',
                            ),
                            trailing: Text(
                              DairyMath.formatMlAsLitres(e.quantityMl),
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                          ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 80),
            ],
          ),
        );
      },
    );
  }
}
