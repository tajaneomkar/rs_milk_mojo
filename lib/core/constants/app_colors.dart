import 'package:flutter/material.dart';

/// Daylight-friendly, high-contrast color palette for outdoor farm use.
class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF1B5E20); // Deep farm green
  static const Color primaryLight = Color(0xFF2E7D32);
  static const Color primaryContainer = Color(0xFFDCEFD8);
  static const Color onPrimaryContainer = Color(0xFF0A2E0D);

  static const Color secondary = Color(0xFF00695C);
  static const Color secondaryContainer = Color(0xFFD0EDE8);

  static const Color background = Color(0xFFFAF8F3); // Warm off-white
  static const Color surface = Color(0xFFFFFFFF);
  static const Color surfaceVariant = Color(0xFFF1EFE8);
  static const Color border = Color(0xFFD6D2C4);

  static const Color textPrimary = Color(0xFF1A1C18);
  static const Color textSecondary = Color(0xFF4F5449);

  // Semantic status colors (always paired with icons & text labels)
  static const Color paid = Color(0xFF1B5E20);
  static const Color paidBg = Color(0xFFE3F2E5);

  static const Color partial = Color(0xFFB26A00);
  static const Color partialBg = Color(0xFFFFF1D6);

  static const Color unpaid = Color(0xFF546E7A);
  static const Color unpaidBg = Color(0xFFE8EEF1);

  static const Color overdue = Color(0xFFB71C1C);
  static const Color overdueBg = Color(0xFFFDE7E7);

  static const Color draft = Color(0xFF4E342E);
  static const Color draftBg = Color(0xFFEFEAE6);

  static const Color pendingSync = Color(0xFF9C4B00);
  static const Color pendingSyncBg = Color(0xFFFFECD9);

  static const Color whatsapp = Color(0xFF128C7E);
}
