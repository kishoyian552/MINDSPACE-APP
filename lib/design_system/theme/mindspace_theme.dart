import 'package:material_ui/material_ui.dart';

import '../tokens/mindspace_palette.dart';
import '../tokens/mindspace_tokens.dart';

/// Builds the light and dark themes from the one token set (AD-13).
///
/// The only `ThemeExtension` registered on either theme is `MindspaceTokens`.
abstract final class MindspaceTheme {
  static ThemeData light() => _build(MindspacePalette.light, Brightness.light);

  static ThemeData dark() => _build(MindspacePalette.dark, Brightness.dark);

  static ThemeData _build(MindspaceTokens tokens, Brightness brightness) {
    final colorScheme =
        ColorScheme.fromSeed(
          seedColor: tokens.accent,
          brightness: brightness,
        ).copyWith(
          surface: tokens.surface,
          onSurface: tokens.ink,
          primary: tokens.accent,
          onPrimary: tokens.onAccent,
          error: tokens.danger,
        );

    final baseTextTheme = Typography.material2021(
      platform: TargetPlatform.android,
    ).black.apply(bodyColor: tokens.ink, displayColor: tokens.inkStrong);

    return ThemeData(
      useMaterial3: true,
      brightness: brightness,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: tokens.canvas,
      canvasColor: tokens.canvas,
      extensions: <ThemeExtension<dynamic>>[tokens],
      textTheme: _textTheme(baseTextTheme, tokens),
      appBarTheme: AppBarTheme(
        backgroundColor: tokens.canvas,
        foregroundColor: tokens.inkStrong,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        centerTitle: false,
        titleTextStyle: baseTextTheme.titleLarge?.copyWith(
          color: tokens.inkStrong,
          fontWeight: FontWeight.w600,
          letterSpacing: -0.2,
        ),
      ),
      cardTheme: CardThemeData(
        color: tokens.surface,
        surfaceTintColor: Colors.transparent,
        elevation: tokens.elevationCard,
        margin: EdgeInsets.zero,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMedium),
          side: BorderSide(color: tokens.outline),
        ),
      ),
      dividerTheme: DividerThemeData(
        color: tokens.outline,
        thickness: 1,
        space: 1,
      ),
      iconTheme: IconThemeData(color: tokens.inkMuted, size: 22),
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: tokens.surfaceSunken,
        hintStyle: baseTextTheme.bodyLarge?.copyWith(color: tokens.inkMuted),
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 14,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMedium),
          borderSide: BorderSide.none,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMedium),
          borderSide: BorderSide(color: tokens.outline),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(tokens.radiusMedium),
          borderSide: BorderSide(color: tokens.accent, width: 2),
        ),
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: tokens.accent,
          foregroundColor: tokens.onAccent,
          minimumSize: Size(64, tokens.minimumTarget),
          padding: const EdgeInsets.symmetric(horizontal: 22),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(tokens.radiusMedium),
          ),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      textButtonTheme: TextButtonThemeData(
        style: TextButton.styleFrom(
          foregroundColor: tokens.accent,
          minimumSize: Size(48, tokens.minimumTarget),
          textStyle: baseTextTheme.labelLarge?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      listTileTheme: ListTileThemeData(
        iconColor: tokens.inkMuted,
        titleTextStyle: baseTextTheme.bodyLarge?.copyWith(
          color: tokens.ink,
          fontWeight: FontWeight.w500,
        ),
        subtitleTextStyle: baseTextTheme.bodyMedium?.copyWith(
          color: tokens.inkMuted,
        ),
        minVerticalPadding: 12,
      ),
      chipTheme: ChipThemeData(
        backgroundColor: tokens.accentSoft,
        labelStyle: baseTextTheme.labelMedium?.copyWith(color: tokens.ink),
        side: BorderSide.none,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(tokens.radiusSmall),
        ),
      ),
      splashFactory: InkSparkle.splashFactory,
      visualDensity: VisualDensity.standard,
    );
  }

  /// The type scale. Every size resolves from the theme — no widget sets its
  /// own font size (AD-13).
  static TextTheme _textTheme(TextTheme base, MindspaceTokens tokens) {
    return base.copyWith(
      displaySmall: base.displaySmall?.copyWith(
        color: tokens.inkStrong,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.8,
      ),
      headlineMedium: base.headlineMedium?.copyWith(
        color: tokens.inkStrong,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.5,
      ),
      headlineSmall: base.headlineSmall?.copyWith(
        color: tokens.inkStrong,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.3,
      ),
      titleLarge: base.titleLarge?.copyWith(
        color: tokens.inkStrong,
        fontWeight: FontWeight.w600,
        letterSpacing: -0.2,
      ),
      titleMedium: base.titleMedium?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w600,
      ),
      titleSmall: base.titleSmall?.copyWith(
        color: tokens.ink,
        fontWeight: FontWeight.w500,
      ),
      bodyLarge: base.bodyLarge?.copyWith(color: tokens.ink, height: 1.5),
      bodyMedium: base.bodyMedium?.copyWith(color: tokens.ink, height: 1.5),
      bodySmall: base.bodySmall?.copyWith(color: tokens.inkMuted, height: 1.4),
      labelLarge: base.labelLarge?.copyWith(color: tokens.ink),
      labelMedium: base.labelMedium?.copyWith(color: tokens.inkMuted),
      labelSmall: base.labelSmall?.copyWith(
        color: tokens.inkMuted,
        letterSpacing: 0.4,
      ),
    );
  }
}
