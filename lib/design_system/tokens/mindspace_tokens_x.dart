import 'package:material_ui/material_ui.dart';

import 'mindspace_tokens.dart';

/// Convenience access to the one token set (AD-13).
extension MindspaceTokensContext on BuildContext {
  MindspaceTokens get tokens =>
      Theme.of(this).extension<MindspaceTokens>() ??
      MindspaceTokensExtension.fallback;

  ColorScheme get colors => Theme.of(this).colorScheme;

  TextTheme get text => Theme.of(this).textTheme;
}

/// A fallback used only if a widget is built outside a `MindspaceTheme` — for
/// example in a bare test harness. It mirrors the light palette so the app
/// never renders with undefined colours.
abstract final class MindspaceTokensExtension {
  static const fallback = MindspaceTokens(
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
}
