import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Colours come from the hourglass in the Refocus logo: sand marks time, green marks actions.
/// The session screen is always dark, whatever theme the phone uses.
@immutable
class RefocusColors extends ThemeExtension<RefocusColors> {
  final Color background;
  final Color surface;
  final Color surfaceStrong;
  final Color ink;
  final Color muted;
  final Color line;
  final Color action;
  final Color onAction;
  final Color sand;
  final Color sandText;
  final Color onSand;
  final Color danger;
  final Color onDanger;

  const RefocusColors({
    required this.background,
    required this.surface,
    required this.surfaceStrong,
    required this.ink,
    required this.muted,
    required this.line,
    required this.action,
    required this.onAction,
    required this.sand,
    required this.sandText,
    required this.onSand,
    required this.danger,
    required this.onDanger,
  });

  static const day = RefocusColors(
    background: Color(0xFFF2F4F0),
    surface: Color(0xFFFFFFFF),
    surfaceStrong: Color(0xFFE4E9E2),
    ink: Color(0xFF16211E),
    muted: Color(0xFF55635E),
    line: Color(0xFFD3DAD3),
    action: Color(0xFF1C5C52),
    onAction: Color(0xFFFFFFFF),
    sand: Color(0xFFE3A43B),
    sandText: Color(0xFF7D5209),
    onSand: Color(0xFF1D1606),
    danger: Color(0xFFB3372B),
    onDanger: Color(0xFFFFFFFF),
  );

  static const night = RefocusColors(
    background: Color(0xFF101715),
    surface: Color(0xFF19221F),
    surfaceStrong: Color(0xFF24302C),
    ink: Color(0xFFEDF2EE),
    muted: Color(0xFF9DADA6),
    line: Color(0xFF2F3C37),
    action: Color(0xFF7CC7B6),
    onAction: Color(0xFF0B2A24),
    sand: Color(0xFFEDB450),
    sandText: Color(0xFFEDB450),
    onSand: Color(0xFF1D1606),
    danger: Color(0xFFF08A7C),
    onDanger: Color(0xFF3A0D07),
  );

  @override
  RefocusColors copyWith() => this;

  @override
  RefocusColors lerp(RefocusColors? other, double t) => t < 0.5 || other == null ? this : other;
}

extension RefocusThemeContext on BuildContext {
  RefocusColors get colors => Theme.of(this).extension<RefocusColors>()!;
  TextTheme get text => Theme.of(this).textTheme;
}

class AppTheme {
  static const radius = BorderRadius.all(Radius.circular(14));

  static ThemeData get light => _build(RefocusColors.day, Brightness.light);
  static ThemeData get dark => _build(RefocusColors.night, Brightness.dark);

  static SystemUiOverlayStyle overlayFor(Brightness brightness) {
    final icons = brightness == Brightness.dark ? Brightness.light : Brightness.dark;
    return SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: icons,
      systemNavigationBarColor: Colors.transparent,
      systemNavigationBarIconBrightness: icons,
    );
  }

  static ThemeData _build(RefocusColors c, Brightness brightness) {
    TextStyle style(double size, FontWeight weight, {double height = 1.35, Color? color, double spacing = 0}) =>
        TextStyle(
          fontFamily: 'Lexend',
          fontSize: size,
          fontWeight: weight,
          height: height,
          letterSpacing: spacing,
          color: color ?? c.ink,
        );

    final text = TextTheme(
      displayLarge: style(72, FontWeight.w500, height: 1, spacing: -2),
      headlineLarge: style(30, FontWeight.w600, height: 1.15, spacing: -0.6),
      headlineMedium: style(24, FontWeight.w600, height: 1.2, spacing: -0.4),
      titleLarge: style(18, FontWeight.w600, height: 1.3),
      titleMedium: style(16, FontWeight.w500, height: 1.3),
      bodyLarge: style(16, FontWeight.w400, height: 1.45),
      bodyMedium: style(14, FontWeight.w400, height: 1.45, color: c.muted),
      bodySmall: style(13, FontWeight.w400, height: 1.4, color: c.muted),
      labelLarge: style(16, FontWeight.w600, height: 1.2),
      labelMedium: style(12, FontWeight.w500, height: 1.2),
    );

    final outline = OutlineInputBorder(borderRadius: radius, borderSide: BorderSide(color: c.line));

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      fontFamily: 'Lexend',
      scaffoldBackgroundColor: c.background,
      extensions: [c],
      textTheme: text,
      colorScheme: ColorScheme(
        brightness: brightness,
        primary: c.action,
        onPrimary: c.onAction,
        secondary: c.sand,
        onSecondary: c.onSand,
        error: c.danger,
        onError: c.onDanger,
        surface: c.surface,
        onSurface: c.ink,
        onSurfaceVariant: c.muted,
        outline: c.line,
        outlineVariant: c.line,
      ),
      appBarTheme: AppBarTheme(
        backgroundColor: c.background,
        foregroundColor: c.ink,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: text.titleLarge,
        systemOverlayStyle: overlayFor(brightness),
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        indicatorColor: c.surfaceStrong,
        height: 68,
        iconTheme: WidgetStateProperty.resolveWith(
          (s) => IconThemeData(color: s.contains(WidgetState.selected) ? c.action : c.muted),
        ),
        labelTextStyle: WidgetStateProperty.resolveWith(
          (s) => text.labelMedium!.copyWith(color: s.contains(WidgetState.selected) ? c.ink : c.muted),
        ),
      ),
      dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
      dialogTheme: DialogThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: text.titleLarge,
        contentTextStyle: text.bodyMedium,
      ),
      bottomSheetTheme: BottomSheetThemeData(
        backgroundColor: c.surface,
        surfaceTintColor: Colors.transparent,
        showDragHandle: true,
      ),
      snackBarTheme: SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
        backgroundColor: c.ink,
        contentTextStyle: text.bodyMedium!.copyWith(color: c.background),
        actionTextColor: c.sand,
      ),
      switchTheme: SwitchThemeData(
        thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onAction : c.muted,
        ),
        trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.action : c.surfaceStrong,
        ),
        trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.action : c.muted,
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: c.surface,
        hintStyle: text.bodyLarge!.copyWith(color: c.muted),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        border: outline,
        enabledBorder: outline,
        focusedBorder: outline.copyWith(borderSide: BorderSide(color: c.action, width: 2)),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(foregroundColor: c.action, textStyle: text.titleMedium),
      ),
    );
  }
}
