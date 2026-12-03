import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Bảng màu của app — mọi mã màu nằm ở đây.
abstract final class AppColors {
  static const brand = Color(0xFF2F54EB);
  static const brandDark = Color(0xFF2443C9);
  static const brandDeep = Color(0xFF16288C);
  static const brandSoft = Color(0xFFEEF2FF);
  static const accent = Color(0xFFFF8A3D);
  static const accentSoft = Color(0xFFFFF1E7);
  static const success = Color(0xFF12B76A);
  static const successSoft = Color(0xFFE7F8F0);
  static const danger = Color(0xFFF04438);
  static const dangerSoft = Color(0xFFFEECEB);
  static const ink = Color(0xFF101828);
  static const body = Color(0xFF344054);
  static const muted = Color(0xFF667085);
  static const line = Color(0xFFEAECF0);
  static const bg = Color(0xFFF5F7FB);

  static const brandGradient = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [brand, brandDeep],
  );
}

abstract final class AppShadows {
  static const card = [
    BoxShadow(color: Color(0x14101828), blurRadius: 24, offset: Offset(0, 8)),
    BoxShadow(color: Color(0x0A101828), blurRadius: 4, offset: Offset(0, 1)),
  ];
  static const soft = [
    BoxShadow(color: Color(0x1A101828), blurRadius: 12, offset: Offset(0, 4)),
  ];
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.brand,
      primary: AppColors.brand,
      secondary: AppColors.accent,
      error: AppColors.danger,
      surface: Colors.white,
    ),
    scaffoldBackgroundColor: AppColors.bg,
  );
  final text = GoogleFonts.beVietnamProTextTheme(
    base.textTheme,
  ).apply(bodyColor: AppColors.ink, displayColor: AppColors.ink);
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(12));
  const minSize = Size.fromHeight(44);
  final label = text.titleSmall?.copyWith(fontWeight: FontWeight.w600);

  return base.copyWith(
    textTheme: text.copyWith(
      headlineMedium: text.headlineMedium?.copyWith(
        fontWeight: FontWeight.w700,
        letterSpacing: -0.5,
      ),
      titleLarge: text.titleLarge?.copyWith(fontWeight: FontWeight.w700),
      titleMedium: text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
      bodySmall: text.bodySmall?.copyWith(color: AppColors.muted),
    ),
    appBarTheme: AppBarTheme(
      backgroundColor: AppColors.bg,
      surfaceTintColor: Colors.transparent,
      centerTitle: true,
      titleTextStyle: text.titleMedium?.copyWith(fontWeight: FontWeight.w700),
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        minimumSize: minSize,
        shape: shape,
        textStyle: label,
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        minimumSize: minSize,
        shape: shape,
        textStyle: label,
        side: const BorderSide(color: AppColors.line, width: 1.5),
        foregroundColor: AppColors.ink,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.ink,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      contentTextStyle: text.bodyMedium?.copyWith(color: Colors.white),
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: Colors.white,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
    ),
    dividerTheme: const DividerThemeData(color: AppColors.line, space: 1),
  );
}
