import 'dart:math';

import 'package:flutter/painting.dart';

/// Below this there is nothing worth enlarging. The shaders that double the
/// picture carry the same number.
const double _worthwhile = 1.05;

/// Keeps a tall video that fills a wide screen from using up the memory.
const double _mostPixels = 6500000;

/// The size to draw [video] at while it is upscaled and shown in [shown], both
/// in pixels, or null when the size of the video itself is enough.
///
/// Frames are otherwise drawn at the video's own size and stretched to the
/// screen afterwards, which leaves Anime4K nothing to enlarge. Drawn as large
/// as it is shown, every pixel Anime4K makes is one pixel of the screen.
Size? upscaledSize({
  required Size video,
  required Size shown,
  required BoxFit fit,
}) {
  if (video.isEmpty || shown.isEmpty || !shown.isFinite) return null;
  final across = shown.width / video.width;
  final down = shown.height / video.height;
  if (fit == BoxFit.fill) {
    return max(across, down) < _worthwhile
        ? null
        : Size(shown.width.roundToDouble(), shown.height.roundToDouble());
  }
  final scale = min(
    fit == BoxFit.cover ? max(across, down) : min(across, down),
    sqrt(_mostPixels / (video.width * video.height)),
  );
  if (scale < _worthwhile) return null;
  return Size(
    _centred(video.width * scale, shown.width),
    _centred(video.height * scale, shown.height),
  );
}

/// The whole number nearest to [length] that leaves the same number of pixels
/// on both sides within [space], so that the picture doesn't end up between
/// two pixels of the screen.
double _centred(double length, double space) {
  final whole = space.roundToDouble();
  return whole - 2 * ((whole - length) / 2).roundToDouble();
}

/// [size] as people write it, such as 1920 × 1080.
String pixels(Size size) => '${size.width.toInt()} × ${size.height.toInt()}';
