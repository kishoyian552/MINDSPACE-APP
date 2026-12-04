import 'package:material_ui/material_ui.dart';

import 'mindspace_tokens.dart';

/// The light and dark token sets.
///
/// The palette is tinted rather than pure black or pure white. Every
/// foreground/background pair used in the app meets WCAG 2.2 AA — 4.5:1 for
/// body text and 3:1 for large text and meaningful graphics (AD-23). The
/// ratios are asserted in `test/design_system/theme_contrast_test.dart`.
abstract final class MindspacePalette {
  /// Warm, low-glare light surfaces — closer to paper than to screen white.
  static const light = MindspaceTokens(
    canvas: Color(0xFFF7F5F2),
    surface: Color(0xFFFFFDFB),
    surfaceRaised: Color(0xFFFFFFFF),
    surfaceSunken: Color(0xFFEDEAE4),
    ink: Color(0xFF2B2724),
    inkStrong: Color(0xFF171412),
    inkMuted: Color(0xFF6E6862),
    accent: Color(0xFF3A5F8A),
    accentSoft: Color(0xFFDCE5F0),
    onAccent: Color(0xFFF7F5F2),
    outline: Color(0xFFD5CFC7),
    danger: Color(0xFF9B2C2C),
    warning: Color(0xFF8A5A16),
    success: Color(0xFF2F6B45),
    gutter: 20,
    sectionGap: 28,
    itemGap: 12,
    tightGap: 6,
    radiusSmall: 8,
    radiusMedium: 14,
    radiusLarge: 22,
    elevationCard: 1,
    motionFast: Duration(milliseconds: 150),
    motionMedium: Duration(milliseconds: 260),
    motionSlow: Duration(milliseconds: 420),
    minimumTarget: 48,
  );

  /// Cool, low-glare dark surfaces. The accent is lifted to keep its contrast
  /// against the dark canvas.
  static const dark = MindspaceTokens(
    canvas: Color(0xFF16181B),
    surface: Color(0xFF1E2125),
    surfaceRaised: Color(0xFF262A2F),
    surfaceSunken: Color(0xFF101214),
    ink: Color(0xFFE3DFDA),
    inkStrong: Color(0xFFF6F3EF),
    inkMuted: Color(0xFFADA7A0),
    accent: Color(0xFF8FB4E3),
    accentSoft: Color(0xFF26313F),
    onAccent: Color(0xFF12171E),
    outline: Color(0xFF3A4046),
    danger: Color(0xFFE08A85),
    warning: Color(0xFFE0B268),
    success: Color(0xFF7FC79B),
    gutter: 20,
    sectionGap: 28,
    itemGap: 12,
    tightGap: 6,
    radiusSmall: 8,
    radiusMedium: 14,
    radiusLarge: 22,
    elevationCard: 1,
    motionFast: Duration(milliseconds: 150),
    motionMedium: Duration(milliseconds: 260),
    motionSlow: Duration(milliseconds: 420),
    minimumTarget: 48,
  );
}
