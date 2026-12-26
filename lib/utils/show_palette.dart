import 'dart:ui' show Color;

import 'package:flutter/painting.dart' show HSLColor;

/// Colours for a show's page, made from its cover.
///
/// Lightness is fixed and only the hue comes from the cover, so white text
/// always reads on [background] and black text on [accent].
class ShowPalette {
  const ShowPalette._({
    required this.background,
    required this.surface,
    required this.accent,
    required this.glow,
  });

  /// Greys, for covers without a colour.
  static const neutral = ShowPalette._(
    background: Color(0xFF000000),
    surface: Color(0xFF1C1C1E),
    accent: Color(0xFFFFFFFF),
    glow: Color(0xFF2A2A2C),
  );

  factory ShowPalette.from(Color seed) {
    final hsl = HSLColor.fromColor(seed);
    if (hsl.saturation < 0.06 || hsl.lightness < 0.03) return neutral;
    Color shade(double saturation, double lightness) => HSLColor.fromAHSL(
          1,
          hsl.hue,
          (hsl.saturation * saturation).clamp(0.12, saturation),
          lightness,
        ).toColor();
    return ShowPalette._(
      background: shade(0.42, 0.12),
      surface: shade(0.34, 0.21),
      accent: shade(0.62, 0.78),
      glow: shade(0.48, 0.30),
    );
  }

  /// From AniList's `#rrggbb`; null when there is none.
  static ShowPalette? parse(String? hex) {
    final value = hex == null || hex.length != 7
        ? null
        : int.tryParse(hex.substring(1), radix: 16);
    return value == null ? null : ShowPalette.from(Color(0xFF000000 | value));
  }

  final Color background;
  final Color surface;
  final Color accent;
  final Color glow;
}
