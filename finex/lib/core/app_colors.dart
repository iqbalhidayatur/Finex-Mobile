import 'package:flutter/material.dart';

class AppColors {
  AppColors._();

  static const primary = Color(0xFF3C7A4E);
  static const primaryDark = Color(0xFF2D5B3A);
  static const primaryLight = Color(0xFF9FD3AC);
  static const danger = Color(0xFFD13C3C);
  static const dangerText = Color(0xFFF0365A);

  static const background = Color(0xFFF6F7F9);
  static const reportBackground = Color(0xFFF3F5F8);
  static const card = Colors.white;
  static const border = Color(0xFFE9EDF2);
  static const placeholder = Color(0xFFF1F4F8);

  static const textDark = Color(0xFF0F172A);
  static const textGrey = Color(0xFF64748B);
  static const textLight = Color(0xFF94A3B8);
  static const track = Color(0xFFE2E8F0);

  static const darkBackground = Color(0xFF0F172A);
  static const darkSurface = Color(0xFF1E293B);
  static const darkBorder = Color(0xFF334155);
  static const darkText = Color(0xFFF1F5F9);
  static const darkSubtext = Color(0xFF94A3B8);

  static bool isDark(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark;

  static Color scaffoldBg(BuildContext context) =>
      isDark(context) ? darkBackground : background;

  static Color reportBg(BuildContext context) =>
      isDark(context) ? darkBackground : reportBackground;

  static Color surface(BuildContext context) =>
      isDark(context) ? darkSurface : card;

  static Color mutedSurface(BuildContext context) =>
      isDark(context) ? darkBackground : placeholder;

  static Color cardBorder(BuildContext context) =>
      isDark(context) ? darkBorder : border;

  static Color onSurface(BuildContext context) =>
      isDark(context) ? darkText : textDark;

  static Color subtext(BuildContext context) =>
      isDark(context) ? darkSubtext : textGrey;

  static Color trackColor(BuildContext context) =>
      isDark(context) ? darkBorder : track;
}
