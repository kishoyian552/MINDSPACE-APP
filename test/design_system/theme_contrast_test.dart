import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mindspace/design_system/theme/mindspace_theme.dart';
import 'package:mindspace/design_system/tokens/mindspace_palette.dart';
import 'package:mindspace/design_system/tokens/mindspace_tokens.dart';

/// The relative luminance of a colour, per WCAG 2.x.
///
/// `Color.r`, `.g` and `.b` are the 0-1 float components.
double _luminance(Color color) {
  double channel(double scaled) {
    return scaled <= 0.03928
        ? scaled / 12.92
        : math.pow((scaled + 0.055) / 1.055, 2.4).toDouble();
  }

  return 0.2126 * channel(color.r) +
      0.4126 * channel(color.g) +
      0.0722 * channel(color.b);
}

/// The WCAG contrast ratio between two colours, from 1 to 21.
double _contrastRatio(Color foreground, Color background) {
  final a = _luminance(foreground);
  final b = _luminance(background);
  final lighter = a > b ? a : b;
  final darker = a > b ? b : a;
  return (lighter + 0.05) / (darker + 0.05);
}

void main() {
  group('theme contrast (WCAG 2.2 AA, AD-23)', () {
    /// The pairs the app actually renders, as (foreground, background, minimum).
    const bodyPairs = <(String, Color, Color)>[
      ('ink on canvas', Color(0xFF2B2724), Color(0xFFF7F5F2)),
      ('ink on surface', Color(0xFF2B2724), Color(0xFFFFFDFB)),
      ('ink on raised surface', Color(0xFF2B2724), Color(0xFFFFFFFF)),
      ('inkStrong on canvas', Color(0xFF171412), Color(0xFFF7F5F2)),
      ('inkMuted on canvas', Color(0xFF6E6862), Color(0xFFF7F5F2)),
      ('inkMuted on surface', Color(0xFF6E6862), Color(0xFFFFFDFB)),
      ('accent on canvas', Color(0xFF3A5F8A), Color(0xFFF7F5F2)),
      ('accent on surface', Color(0xFF3A5F8A), Color(0xFFFFFDFB)),
      ('accent on accentSoft', Color(0xFF3A5F8A), Color(0xFFDCE5F0)),
      ('onAccent on accent', Color(0xFFF7F5F2), Color(0xFF3A5F8A)),
      ('danger on surface', Color(0xFF9B2C2C), Color(0xFFFFFDFB)),
      ('success on surface', Color(0xFF2F6B45), Color(0xFFFFFDFB)),
      ('warning on surface', Color(0xFF8A5A16), Color(0xFFFFFDFB)),
      ('ink on accentSoft', Color(0xFF2B2724), Color(0xFFDCE5F0)),
    ];

    const darkBodyPairs = <(String, Color, Color)>[
      ('ink on canvas', Color(0xFFE3DFDA), Color(0xFF16181B)),
      ('ink on surface', Color(0xFFE3DFDA), Color(0xFF1E2125)),
      ('ink on raised surface', Color(0xFFE3DFDA), Color(0xFF262A2F)),
      ('inkStrong on canvas', Color(0xFFF6F3EF), Color(0xFF16181B)),
      ('inkMuted on canvas', Color(0xFFADA7A0), Color(0xFF16181B)),
      ('inkMuted on surface', Color(0xFFADA7A0), Color(0xFF1E2125)),
      ('accent on canvas', Color(0xFF8FB4E3), Color(0xFF16181B)),
      ('accent on surface', Color(0xFF8FB4E3), Color(0xFF1E2125)),
      ('accent on accentSoft', Color(0xFF8FB4E3), Color(0xFF26313F)),
      ('onAccent on accent', Color(0xFF12171E), Color(0xFF8FB4E3)),
      ('danger on surface', Color(0xFFE08A85), Color(0xFF1E2125)),
      ('success on surface', Color(0xFF7FC79B), Color(0xFF1E2125)),
      ('warning on surface', Color(0xFFE0B268), Color(0xFF1E2125)),
      ('ink on accentSoft', Color(0xFFE3DFDA), Color(0xFF26313F)),
    ];

    test('every light-theme body pair meets 4.5:1', () {
      for (final (name, foreground, background) in bodyPairs) {
        final ratio = _contrastRatio(foreground, background);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$name has a contrast ratio of $ratio, below 4.5:1',
        );
      }
    });

    test('every dark-theme body pair meets 4.5:1', () {
      for (final (name, foreground, background) in darkBodyPairs) {
        final ratio = _contrastRatio(foreground, background);
        expect(
          ratio,
          greaterThanOrEqualTo(4.5),
          reason: '$name has a contrast ratio of $ratio, below 4.5:1',
        );
      }
    });

    test('meaningful graphics meet 3:1 against their surface', () {
      const graphicsPairs = <(String, Color, Color)>[
        ('accent on surface', Color(0xFF3A5F8A), Color(0xFFFFFDFB)),
        ('danger on surface', Color(0xFF9B2C2C), Color(0xFFFFFDFB)),
        ('success on surface', Color(0xFF2F6B45), Color(0xFFFFFDFB)),
        ('dark accent on surface', Color(0xFF8FB4E3), Color(0xFF1E2125)),
        ('dark danger on surface', Color(0xFFE08A85), Color(0xFF1E2125)),
        ('dark success on surface', Color(0xFF7FC79B), Color(0xFF1E2125)),
      ];

      for (final (name, foreground, background) in graphicsPairs) {
        final ratio = _contrastRatio(foreground, background);
        expect(
          ratio,
          greaterThanOrEqualTo(3.0),
          reason: '$name has a contrast ratio of $ratio, below 3:1',
        );
      }
    });

    test('the palette uses no pure black and no pure white', () {
      for (final tokens in [MindspacePalette.light, MindspacePalette.dark]) {
        expect(tokens.canvas, isNot(const Color(0xFF000000)));
        expect(tokens.surface, isNot(const Color(0xFFFFFFFF)));
        expect(tokens.ink, isNot(const Color(0xFF000000)));
        expect(tokens.ink, isNot(const Color(0xFFFFFFFF)));
      }
    });
  });

  group('theme shape (AD-13)', () {
    test('exactly one ThemeExtension is registered, and it is the tokens', () {
      for (final theme in [MindspaceTheme.light(), MindspaceTheme.dark()]) {
        final extensions = theme.extensions.values.toList();
        expect(extensions, hasLength(1));
        expect(extensions.first, isA<MindspaceTokens>());
      }
    });

    test('the tokens round-trip through the theme', () {
      for (final theme in [MindspaceTheme.light(), MindspaceTheme.dark()]) {
        final tokens = theme.extension<MindspaceTokens>();
        expect(tokens, isNotNull);
        expect(tokens!.minimumTarget, greaterThanOrEqualTo(48));
      }
    });

    test('the light and dark palettes differ', () {
      expect(
        MindspacePalette.light.canvas,
        isNot(equals(MindspacePalette.dark.canvas)),
      );
      expect(
        MindspacePalette.light.ink,
        isNot(equals(MindspacePalette.dark.ink)),
      );
    });
  });
}
