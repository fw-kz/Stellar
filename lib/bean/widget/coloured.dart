import 'dart:typed_data';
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

  /// The same colours for a [png] that is to be kept.
  static Future<Uint8List> paint(Uint8List png, ColourLook look) async {
    final program = _program;
    if (program == null || look.isOriginal) return png;
    final codec = await ui.instantiateImageCodec(png);
    final image = (await codec.getNextFrame()).image;
    codec.dispose();
    final size = Size(image.width.toDouble(), image.height.toDouble());
    final shader = program.fragmentShader()
      ..setFloat(0, size.width)
      ..setFloat(1, size.height)
      ..setImageSampler(0, image);
    for (final (i, value) in look.uniforms.indexed) {
      shader.setFloat(i + 2, value);
    }
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawRect(Offset.zero & size, Paint()..shader = shader);
    final picture = recorder.endRecording();
    final painted = await picture.toImage(image.width, image.height);
    try {
      final data = await painted.toByteData(format: ui.ImageByteFormat.png);
      return data == null ? png : Uint8List.sublistView(data);
    } finally {
      painted.dispose();
      picture.dispose();
      shader.dispose();
      image.dispose();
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
