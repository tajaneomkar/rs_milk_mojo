import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/l10n/l10n.dart';
import '../../../state/session_cubit.dart';
import '../../widgets/common.dart';

/// मराठी / हिंदी / English chips. Changes the app language immediately.
class LanguagePicker extends StatelessWidget {
  const LanguagePicker({super.key, this.onChanged, this.value});

  /// When given, the choice is reported instead of applied immediately.
  final ValueChanged<String>? onChanged;
  final String? value;

  /// Applies [code] as the app language right away.
  static void apply(BuildContext context, String code) =>
      context.read<SessionCubit>().setLanguage(code);

  @override
  Widget build(BuildContext context) {
    final current =
        value ?? context.select((SessionCubit c) => c.state.language);
    return ChoiceChips<String>(
      values: L10n.languages,
      selected: current,
      labelOf: (code) => context.tr('lang_$code'),
      iconOf: (code) => code == current ? Icons.check_rounded : null,
      onSelected: (code) {
        if (onChanged != null) {
          onChanged!(code);
        } else {
          apply(context, code);
        }
      },
    );
  }
}
