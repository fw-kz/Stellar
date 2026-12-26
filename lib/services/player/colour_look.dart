import 'dart:math' as math;

/// The looks to choose from. Each sets the sliders, and most add a character
/// of their own that the sliders don't have.
enum ColourPreset {
  original('Original'),
  natural('Natural', contrast: 12, colour: 18, black: 0.006),
  vivid(
    'Vivid',
    contrast: 24,
    colour: 44,
    saturation: 0.12,
    black: 0.010,
  ),
  cinema(
    'Cinema',
    contrast: 36,
    colour: 8,
    warmth: 12,
    saturation: -0.05,
    split: 0.7,
    black: 0.006,
  ),
  warm('Warm', contrast: 14, colour: 18, warmth: 40, black: 0.004),
  cool('Cool', contrast: 17, colour: 16, warmth: -35, black: 0.006),
  bright('Bright', brightness: 30, contrast: 12, colour: 22, pivot: 0.45),
  retro(
    'Retro',
    contrast: 7,
    colour: 4,
    warmth: 28,
    saturation: -0.14,
    split: 0.55,
    fade: 0.035,
  );

  const ColourPreset(
    this.label, {
    this.brightness = 0,
    this.contrast = 0,
    this.colour = 0,
    this.warmth = 0,
    this.pivot = 0.4,
    this.saturation = 0,
    this.split = 0,
    this.black = 0,
    this.fade = 0,
  });

  final String label;

  /// Where the sliders start.
  final int brightness;
  final int contrast;
  final int colour;
  final int warmth;

  /// See `shaders/colour.frag`.
  final double pivot;
  final double saturation;
  final double split;
  final double black;
  final double fade;

  ColourLook get look => ColourLook(
        preset: this,
        brightness: brightness,
        contrast: contrast,
        colour: colour,
        warmth: warmth,
      );
}

/// The colours a video is shown in: a preset and its four sliders.
class ColourLook {
  const ColourLook({
    required this.preset,
    this.brightness = 0,
    this.contrast = 0,
    this.colour = 0,
    this.warmth = 0,
  });

  static const original = ColourLook(preset: ColourPreset.original);

  /// The sliders go from -[range] to [range].
  static const range = 50;

  final ColourPreset preset;
  final int brightness;
  final int contrast;
  final int colour;
  final int warmth;

  /// Whether the video stays as it is.
  bool get isOriginal => this == original;

  /// Whether a slider has moved since the preset was chosen.
  bool get isAdjusted => this != preset.look;

  ColourLook copyWith({
    int? brightness,
    int? contrast,
    int? colour,
    int? warmth,
  }) =>
      ColourLook(
        preset: preset,
        brightness: brightness ?? this.brightness,
        contrast: contrast ?? this.contrast,
        colour: colour ?? this.colour,
        warmth: warmth ?? this.warmth,
      );

  /// The numbers `shaders/colour.frag` asks for, in its order.
  List<double> get uniforms => [
        warmth / range,
        brightness / range,
        contrast / 120,
        preset.pivot,
        math.max(colour, 0) / 75,
        math.max(
          preset.saturation + math.min(colour, 0) / range,
          -1,
        ),
        preset.split,
        preset.black,
        preset.fade,
      ];

  String encode() =>
      [preset.name, brightness, contrast, colour, warmth].join(' ');

  /// Reads what [encode] wrote. Anything else is the original.
  static ColourLook decode(String text) {
    final parts = text.split(' ');
    final preset = ColourPreset.values.asNameMap()[parts.first];
    final sliders = [
      for (final part in parts.skip(1)) int.tryParse(part),
    ].whereType<int>().map((value) => value.clamp(-range, range)).toList();
    if (preset == null || sliders.length != 4) return original;
    return ColourLook(
      preset: preset,
      brightness: sliders[0],
      contrast: sliders[1],
      colour: sliders[2],
      warmth: sliders[3],
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ColourLook &&
      other.preset == preset &&
      other.brightness == brightness &&
      other.contrast == contrast &&
      other.colour == colour &&
      other.warmth == warmth;

  @override
  int get hashCode =>
      Object.hash(preset, brightness, contrast, colour, warmth);
}
