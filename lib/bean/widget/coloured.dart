import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/player/colour_look.dart';

/// Shows [child] in the colours of [look].
class Coloured extends StatefulWidget {
  const Coloured({super.key, required this.look, required this.child});

  final ColourLook look;
  final Widget child;

  static ui.FragmentProgram? _program;

  /// Whether this device can change colours at all.
  static bool get supported => _program != null;

  /// Call once before the first frame.
  static Future<void> load() async {
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/colour.frag');
    } catch (e) {
      KazumiLogger().w('Coloured: shader unavailable', error: e);
    }
  }

  @override
  State<Coloured> createState() => _ColouredState();
}

class _ColouredState extends State<Coloured> {
  final ui.FragmentShader? _shader = Coloured._program?.fragmentShader();

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final shader = _shader;
    if (shader == null) return widget.child;
    for (final (i, value) in widget.look.uniforms.indexed) {
      // The engine fills the first two with the size of the picture.
      shader.setFloat(i + 2, value);
    }
    return ImageFiltered(
      // Off rather than gone, so that the video keeps its place in the tree.
      enabled: !widget.look.isOriginal,
      imageFilter: ui.ImageFilter.shader(shader),
      child: widget.child,
    );
  }
}
