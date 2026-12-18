import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import 'feedback.dart';

enum AsyncButtonStyle { filled, outlined, text }

/// A button for actions that take time (saving, sharing…).
///
/// Shows a spinner while working and ignores extra taps, so the farmer can
/// never submit twice. Errors thrown by [onPressed] are shown as a friendly
/// message automatically.
class AsyncButton extends StatefulWidget {
  const AsyncButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.style = AsyncButtonStyle.filled,
    this.expand = false,
    this.color,
    this.foregroundColor,
  });

  final String label;
  final IconData? icon;

  /// Null disables the button.
  final Future<void> Function()? onPressed;
  final AsyncButtonStyle style;
  final bool expand;
  final Color? color;
  final Color? foregroundColor;

  @override
  State<AsyncButton> createState() => _AsyncButtonState();
}

class _AsyncButtonState extends State<AsyncButton> {
  bool _busy = false;

  Future<void> _run() async {
    if (_busy || widget.onPressed == null) return;
    setState(() => _busy = true);
    try {
      await widget.onPressed!();
    } catch (e) {
      if (mounted) showError(context, e);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null && !_busy;
    final fg =
        widget.foregroundColor ??
        (widget.style == AsyncButtonStyle.filled
            ? AppColors.onPrimary
            : AppColors.primaryDark);
    final Widget leading = _busy
        ? SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2.4, color: fg),
          )
        : (widget.icon != null
              ? Icon(widget.icon, size: 22)
              : const SizedBox.shrink());
    final hasLeading = _busy || widget.icon != null;
    final label = Flexible(
      child: Text(
        widget.label,
        textAlign: TextAlign.center,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      ),
    );
    final child = Row(
      mainAxisSize: widget.expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (hasLeading) ...[leading, const SizedBox(width: 10)],
        label,
      ],
    );
    // While busy the button keeps its normal colours (a disabled button turns
    // grey and hides the spinner). Extra taps are ignored by [_run].
    final onTap = enabled || _busy ? _run : null;
    final Widget button;
    switch (widget.style) {
      case AsyncButtonStyle.filled:
        button = FilledButton(
          onPressed: onTap,
          style: widget.color == null
              ? null
              : FilledButton.styleFrom(
                  backgroundColor: widget.color,
                  foregroundColor:
                      widget.foregroundColor ?? AppColors.onPrimary,
                ),
          child: child,
        );
      case AsyncButtonStyle.outlined:
        button = OutlinedButton(
          onPressed: onTap,
          style: widget.foregroundColor == null
              ? null
              : OutlinedButton.styleFrom(
                  foregroundColor: widget.foregroundColor,
                ),
          child: child,
        );
      case AsyncButtonStyle.text:
        button = TextButton(onPressed: onTap, child: child);
    }
    return widget.expand
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }
}
