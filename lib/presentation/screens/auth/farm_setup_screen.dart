import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../domain/models/enums.dart';
import '../../../domain/models/farm.dart';
import '../../../state/session_cubit.dart';
import '../../shell/app_shell.dart';
import '../../widgets/common.dart';
import 'farm_form.dart';

/// First-time setup: only the essentials.
class FarmSetupScreen extends StatelessWidget {
  const FarmSetupScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionCubit>();
    final user = session.state.user!;
    final l = context.l10n;
    final initial = Farm(
      id: user.uid,
      farmerName: user.name,
      dairyName: '',
      phone: '',
      ratePaise: 0,
      shift: ShiftChoice.morning,
      language: session.state.language,
      createdAt: DateTime.now(),
    );
    return Scaffold(
      appBar: AppBar(
        title: Text(l.t('setup_title')),
        actions: [
          IconButton(
            tooltip: l.t('logout'),
            onPressed: () => session.signOut(),
            icon: const Icon(Icons.logout_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: pagePadding(context, bottom: 32),
          child: PageBody(
            maxWidth: 560,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const BrandMark(size: 48),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Text(
                        l.t('setup_subtitle'),
                        style: const TextStyle(color: AppColors.textSecondary),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 18),
                FarmForm(
                  initial: initial,
                  submitLabel: l.t('start_using'),
                  submitIcon: Icons.arrow_forward_rounded,
                  applyLanguageImmediately: true,
                  onSubmit: (farm) async {
                    final messenger = ScaffoldMessenger.of(context);
                    final done = context.tr('setup_done');
                    await session.completeSetup(farm);
                    messenger.showSnackBar(SnackBar(content: Text(done)));
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
