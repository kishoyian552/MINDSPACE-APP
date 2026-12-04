import 'package:material_ui/material_ui.dart';

/// The single token source for the whole application.
///
/// Every colour, spacing, radius, elevation and motion value in Mindspace
/// resolves from here. There is exactly one `ThemeExtension` type in the app
/// (AD-13): a feature that needs a value beyond this set adds a named field to
/// this class rather than declaring a second extension.
///
/// The colours below are tinted rather than pure black or pure white, and the
/// pairings meet WCAG 2.2 AA — 4.5:1 for body text and 3:1 for large text and
/// meaningful graphics (AD-23). `test/design_system/theme_contrast_test.dart`
/// asserts those ratios, so a token change that breaks one fails the suite.
@immutable
class MindspaceTokens extends ThemeExtension<MindspaceTokens> {
  const MindspaceTokens({
    required this.canvas,
    required this.surface,
    required this.surfaceRaised,
    required this.surfaceSunken,
    required this.ink,
    required this.inkStrong,
    required this.inkMuted,
    required this.accent,
    required this.accentSoft,
    required this.onAccent,
    required this.outline,
    required this.danger,
    required this.warning,
    required this.success,
    required this.gutter,
    required this.sectionGap,
    required this.itemGap,
    required this.tightGap,
    required this.radiusSmall,
    required this.radiusMedium,
    required this.radiusLarge,
    required this.elevationCard,
    required this.motionFast,
    required this.motionMedium,
    required this.motionSlow,
    required this.minimumTarget,
  });

  /// Page background — the furthest-back layer.
  final Color canvas;

  /// Default card and sheet background.
  final Color surface;

  /// A surface lifted above [surface], such as a menu or a raised card.
  final Color surfaceRaised;

  /// A surface recessed below [surface], such as a search field's well.
  final Color surfaceSunken;

  /// Body copy. Light enough to read at small sizes (10% lightness).
  final Color ink;

  /// Headings and larger body copy (25% lightness).
  final Color inkStrong;

  /// Secondary labels, captions and relationship metadata (55%).
  final Color inkMuted;

  /// The brand accent — used for primary actions and the Mindspace mark.
  final Color accent;

  /// A low-emphasis wash of [accent], for selected states and tags.
  final Color accentSoft;

  /// Text and icons drawn on top of [accent].
  final Color onAccent;

  /// Hairlines and dividers.
  final Color outline;

  final Color danger;
  final Color warning;
  final Color success;

  /// Screen edge padding.
  final double gutter;

  /// Vertical space between major sections.
  final double sectionGap;

  /// Vertical space between items in a group.
  final double itemGap;

  /// Vertical space inside a single item.
  final double tightGap;

  final double radiusSmall;
  final double radiusMedium;
  final double radiusLarge;

  /// Card elevation as a Material [MaterialStateProperty]-free shadow pair.
  final double elevationCard;

  final Duration motionFast;
  final Duration motionMedium;
  final Duration motionSlow;

  /// The minimum interactive target, 48dp (AD-23).
  final double minimumTarget;

  @override
  MindspaceTokens copyWith({
    Color? canvas,
    Color? surface,
    Color? surfaceRaised,
    Color? surfaceSunken,
    Color? ink,
    Color? inkStrong,
    Color? inkMuted,
    Color? accent,
    Color? accentSoft,
    Color? onAccent,
    Color? outline,
    Color? danger,
    Color? warning,
    Color? success,
    double? gutter,
    double? sectionGap,
    double? itemGap,
    double? tightGap,
    double? radiusSmall,
    double? radiusMedium,
    double? radiusLarge,
    double? elevationCard,
    Duration? motionFast,
    Duration? motionMedium,
    Duration? motionSlow,
    double? minimumTarget,
  }) {
    return MindspaceTokens(
      canvas: canvas ?? this.canvas,
      surface: surface ?? this.surface,
      surfaceRaised: surfaceRaised ?? this.surfaceRaised,
      surfaceSunken: surfaceSunken ?? this.surfaceSunken,
      ink: ink ?? this.ink,
      inkStrong: inkStrong ?? this.inkStrong,
      inkMuted: inkMuted ?? this.inkMuted,
      accent: accent ?? this.accent,
      accentSoft: accentSoft ?? this.accentSoft,
      onAccent: onAccent ?? this.onAccent,
      outline: outline ?? this.outline,
      danger: danger ?? this.danger,
      warning: warning ?? this.warning,
      success: success ?? this.success,
      gutter: gutter ?? this.gutter,
      sectionGap: sectionGap ?? this.sectionGap,
      itemGap: itemGap ?? this.itemGap,
      tightGap: tightGap ?? this.tightGap,
      radiusSmall: radiusSmall ?? this.radiusSmall,
      radiusMedium: radiusMedium ?? this.radiusMedium,
      radiusLarge: radiusLarge ?? this.radiusLarge,
      elevationCard: elevationCard ?? this.elevationCard,
      motionFast: motionFast ?? this.motionFast,
      motionMedium: motionMedium ?? this.motionMedium,
      motionSlow: motionSlow ?? this.motionSlow,
      minimumTarget: minimumTarget ?? this.minimumTarget,
    );
  }

  @override
  MindspaceTokens lerp(covariant MindspaceTokens? other, double t) {
    if (other == null) {
      return this;
    }
    return MindspaceTokens(
      canvas: Color.lerp(canvas, other.canvas, t) ?? canvas,
      surface: Color.lerp(surface, other.surface, t) ?? surface,
      surfaceRaised:
          Color.lerp(surfaceRaised, other.surfaceRaised, t) ?? surfaceRaised,
      surfaceSunken:
          Color.lerp(surfaceSunken, other.surfaceSunken, t) ?? surfaceSunken,
      ink: Color.lerp(ink, other.ink, t) ?? ink,
      inkStrong: Color.lerp(inkStrong, other.inkStrong, t) ?? inkStrong,
      inkMuted: Color.lerp(inkMuted, other.inkMuted, t) ?? inkMuted,
      accent: Color.lerp(accent, other.accent, t) ?? accent,
      accentSoft: Color.lerp(accentSoft, other.accentSoft, t) ?? accentSoft,
      onAccent: Color.lerp(onAccent, other.onAccent, t) ?? onAccent,
      outline: Color.lerp(outline, other.outline, t) ?? outline,
      danger: Color.lerp(danger, other.danger, t) ?? danger,
      warning: Color.lerp(warning, other.warning, t) ?? warning,
      success: Color.lerp(success, other.success, t) ?? success,
      gutter: gutter + (other.gutter - gutter) * t,
      sectionGap: sectionGap + (other.sectionGap - sectionGap) * t,
      itemGap: itemGap + (other.itemGap - itemGap) * t,
      tightGap: tightGap + (other.tightGap - tightGap) * t,
      radiusSmall: radiusSmall + (other.radiusSmall - radiusSmall) * t,
      radiusMedium: radiusMedium + (other.radiusMedium - radiusMedium) * t,
      radiusLarge: radiusLarge + (other.radiusLarge - radiusLarge) * t,
      elevationCard: elevationCard + (other.elevationCard - elevationCard) * t,
      motionFast: motionFast + (other.motionFast - motionFast) * t,
      motionMedium: motionMedium + (other.motionMedium - motionMedium) * t,
      motionSlow: motionSlow + (other.motionSlow - motionSlow) * t,
      minimumTarget: minimumTarget + (other.minimumTarget - minimumTarget) * t,
    );
  }
}
