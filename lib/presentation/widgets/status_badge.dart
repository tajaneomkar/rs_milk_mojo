import 'package:flutter/material.dart';
import '../../core/constants/app_colors.dart';
import '../../core/l10n/app_localizations.dart';
import '../../domain/models/enums.dart';

/// Accessible status pill combining distinct color, icon, and text label.
class StatusBadge extends StatelessWidget {
  const StatusBadge({
    super.key,
    required this.label,
    required this.icon,
    required this.foreground,
    required this.background,
  });

  final String label;
  final IconData icon;
  final Color foreground;
  final Color background;

  factory StatusBadge.invoice(BuildContext context, InvoiceStatus status) {
    final l10n = AppLocalizations.of(context);
    switch (status) {
      case InvoiceStatus.paid:
        return StatusBadge(
          label: l10n.t('paid'),
          icon: Icons.check_circle_outline,
          foreground: AppColors.paid,
          background: AppColors.paidBg,
        );
      case InvoiceStatus.partiallyPaid:
        return StatusBadge(
          label: l10n.t('partially_paid'),
          icon: Icons.timelapse,
          foreground: AppColors.partial,
          background: AppColors.partialBg,
        );
      case InvoiceStatus.overdue:
        return StatusBadge(
          label: l10n.t('overdue'),
          icon: Icons.warning_amber_rounded,
          foreground: AppColors.overdue,
          background: AppColors.overdueBg,
        );
      case InvoiceStatus.draft:
        return StatusBadge(
          label: l10n.t('draft'),
          icon: Icons.edit_note,
          foreground: AppColors.draft,
          background: AppColors.draftBg,
        );
      case InvoiceStatus.unpaid:
        return StatusBadge(
          label: l10n.t('unpaid'),
          icon: Icons.schedule,
          foreground: AppColors.unpaid,
          background: AppColors.unpaidBg,
        );
    }
  }

  factory StatusBadge.delivery(BuildContext context, DeliveryStatus status) {
    final l10n = AppLocalizations.of(context);
    switch (status) {
      case DeliveryStatus.delivered:
        return StatusBadge(
          label: l10n.t('delivered'),
          icon: Icons.check_circle_outline,
          foreground: AppColors.paid,
          background: AppColors.paidBg,
        );
      case DeliveryStatus.skipped:
        return StatusBadge(
          label: l10n.t('skipped'),
          icon: Icons.skip_next,
          foreground: AppColors.partial,
          background: AppColors.partialBg,
        );
      case DeliveryStatus.paused:
        return StatusBadge(
          label: l10n.t('paused'),
          icon: Icons.pause_circle_outline,
          foreground: AppColors.unpaid,
          background: AppColors.unpaidBg,
        );
      case DeliveryStatus.missed:
        return StatusBadge(
          label: l10n.t('missed'),
          icon: Icons.cancel_outlined,
          foreground: AppColors.overdue,
          background: AppColors.overdueBg,
        );
      case DeliveryStatus.draft:
        return StatusBadge(
          label: l10n.t('draft'),
          icon: Icons.edit_note,
          foreground: AppColors.draft,
          background: AppColors.draftBg,
        );
    }
  }

  factory StatusBadge.sync(BuildContext context, SyncRecordState syncState) {
    final l10n = AppLocalizations.of(context);
    switch (syncState) {
      case SyncRecordState.pendingSync:
        return StatusBadge(
          label: l10n.t('pending_sync'),
          icon: Icons.cloud_upload_outlined,
          foreground: AppColors.pendingSync,
          background: AppColors.pendingSyncBg,
        );
      case SyncRecordState.failed:
        return StatusBadge(
          label: l10n.t('sync_failed'),
          icon: Icons.sync_problem,
          foreground: AppColors.overdue,
          background: AppColors.overdueBg,
        );
      case SyncRecordState.synced:
        return StatusBadge(
          label: l10n.t('synced'),
          icon: Icons.cloud_done_outlined,
          foreground: AppColors.paid,
          background: AppColors.paidBg,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: foreground.withValues(alpha: 0.35)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: foreground),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: foreground,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
