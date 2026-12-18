import 'package:flutter/material.dart';

/// Every colour in the app. Change a value here and it changes everywhere;
/// no other file should contain a colour value.
class AppColors {
  AppColors._();

  // Brand. Change these three to re-theme buttons, links and highlights.
  static const Color primary = Color(0xFF2454E6);
  static const Color primaryLight = Color(0xFFDCE6FF);
  static const Color primaryDark = Color(0xFF1A3FB8);

  // Surfaces. The background is tinted so white cards stand out from it.
  static const Color background = Color(0xFFEAF0FA);
  static const Color card = Color(0xFFFFFFFF);
  static const Color border = Color(0xFFD9E2F1);

  // Text.
  static const Color textPrimary = Color(0xFF172033);
  static const Color textSecondary = Color(0xFF56627A);
  static const Color onPrimary = Color(0xFFFFFFFF);

  // Soft accents for icons, tags and avatars.
  static const Color secondary = Color(0xFFD8F0FD);
  static const Color secondaryText = Color(0xFF075985);
  static const Color lavender = Color(0xFFEAE4FE);
  static const Color lavenderText = Color(0xFF5B21B6);

  // Status.
  static const Color success = Color(0xFF2E7D4A);
  static const Color successBg = Color(0xFFDFF1E3);
  static const Color successOnDark = Color(0xFFB9E3C6);
  static const Color error = Color(0xFFC93F3F);
  static const Color errorBg = Color(0xFFFBE6E6);
  static const Color warningText = Color(0xFF8A5A00);
  static const Color warningBg = Color(0xFFFFEFC9);
  static const Color whatsapp = Color(0xFF1F8A5B);

  // Desktop side menu.
  static const Color sidebar = Color(0xFF101C3A);
  static const Color sidebarText = Color(0xFFAEBBDA);
  static const Color sidebarTextActive = Color(0xFFFFFFFF);

  // Depth.
  static const Color transparent = Color(0x00000000);
  static const Color scrim = Color(0x470F172A); // dimming behind popups
  static const Color shadow = Color(0x1F1E3A70);
  static const Color shadowStrong = Color(0x331E293B);
  static const Color brandShadow = Color(0x29172033);

  // Printed bill (PDF). Separate, so re-theming the app leaves bills alone.
  static const Color pdfPaper = Color(0xFFFFFFFF);
  static const Color pdfRowShade = Color(0xFFF8FAFC);
  static const Color pdfText = Color(0xFF1E293B);
  static const Color pdfMuted = Color(0xFF5B687C);
  static const Color pdfLine = Color(0xFFE2E8F0);
  static const Color pdfAccent = Color(0xFFDBEAFE);
  static const Color pdfAccentStrong = Color(0xFF2563EB);
  static const Color pdfTableHeader = Color(0xFFEEF2FF);
}
