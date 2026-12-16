import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../shell/app_shell.dart';

/// Shown while the app starts. Also shows a clear message when the server
/// cannot be reached ([onRetry]) or Firebase failed to start ([fatal]).
class SplashScreen extends StatelessWidget {
  const SplashScreen({super.key, this.onRetry, this.fatal = false});

  final VoidCallback? onRetry;
  final bool fatal;

  @override
  Widget build(BuildContext context) {
    final failed = onRetry != null || fatal;
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const BrandMark(size: 96),
                const SizedBox(height: 20),
                const Text(
                  'RS Milk Mojo',
                  style: TextStyle(
                    fontFamily: 'Poppins',
                    fontSize: 28,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.tr('app_tagline'),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(height: 36),
                if (!failed)
                  const SizedBox(
                    width: 32,
                    height: 32,
                    child: CircularProgressIndicator(strokeWidth: 3),
                  )
                else ...[
                  const Icon(
                    Icons.cloud_off_rounded,
                    color: AppColors.error,
                    size: 40,
                  ),
                  const SizedBox(height: 12),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 360),
                    child: Text(
                      context.tr('err_startup'),
                      textAlign: TextAlign.center,
                    ),
                  ),
                  if (onRetry != null) ...[
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: onRetry,
                      icon: const Icon(Icons.refresh_rounded),
                      label: Text(context.tr('retry')),
                    ),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
