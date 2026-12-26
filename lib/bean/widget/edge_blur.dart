import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:kazumi/services/logging/logger.dart';

/// Softens and darkens what scrolls under the top and bottom of [child], so
/// nothing is cut off by a hard line.
class EdgeBlur extends StatelessWidget {
  const EdgeBlur({
    super.key,
    required this.child,
    this.top = 0,
    this.bottom = 0,
    this.color,
    this.topOpacity,
    this.topInset = 0,
  });

  final Widget child;

  /// Heights of the two soft edges; zero leaves an edge alone.
  final double top;
  final double bottom;

  /// How far below the top of the screen [child] begins.
  final double topInset;

  /// What the edges fade to. The page colour when null.
  final Color? color;

  /// Lets the top edge appear only once something is scrolled under it.
  final Animation<double>? topOpacity;

  static ui.FragmentProgram? _program;

  /// Call once before the first frame.
  static Future<void> load() async {
    if (!ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset('shaders/edge_blur.frag');
    } catch (e) {
      KazumiLogger().w('EdgeBlur: shader unavailable', error: e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final shade = color ?? Theme.of(context).scaffoldBackgroundColor;
    return Stack(
      fit: StackFit.passthrough,
      children: [
        child,
        if (top > 0)
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            height: top,
            child: topOpacity == null
                ? _Edge(
                    color: shade, height: top, atTop: true, inset: topInset)
                : AnimatedBuilder(
                    animation: topOpacity!,
                    builder: (_, _) => topOpacity!.value < 0.01
                        ? const SizedBox.shrink()
                        : _Edge(
                            color: shade,
                            height: top,
                            atTop: true,
                            inset: topInset,
                            strength: topOpacity!.value,
                          ),
                  ),
          ),
        if (bottom > 0)
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            height: bottom,
            child: _Edge(color: shade, height: bottom, atTop: false),
          ),
      ],
    );
  }
}

class _Edge extends StatefulWidget {
  const _Edge({
    required this.color,
    required this.height,
    required this.atTop,
    this.strength = 1,
    this.inset = 0,
  });

  final Color color;
  final double height;
  final bool atTop;
  final double strength;
  final double inset;

  @override
  State<_Edge> createState() => _EdgeState();
}

class _EdgeState extends State<_Edge> {
  ui.FragmentShader? _across;
  ui.FragmentShader? _down;

  @override
  void initState() {
    super.initState();
    _across = EdgeBlur._program?.fragmentShader();
    _down = EdgeBlur._program?.fragmentShader();
  }

  @override
  void dispose() {
    _across?.dispose();
    _down?.dispose();
    super.dispose();
  }

  (ui.ImageFilter, ui.ImageFilter)? _filters(BuildContext context) {
    final across = _across, down = _down;
    if (across == null || down == null) return null;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final screen = View.of(context).physicalSize.height;
    final length = widget.height * ratio;
    // Where the blur is strongest and where it has faded away.
    final start = widget.inset * ratio;
    final full = widget.atTop ? start : screen;
    final clear = widget.atTop ? start + length : screen - length;
    for (final (shader, dx, dy) in [(across, 1.0, 0.0), (down, 0.0, 1.0)]) {
      shader
        ..setFloat(2, dx)
        ..setFloat(3, dy)
        ..setFloat(4, full)
        ..setFloat(5, clear)
        ..setFloat(6, 13 * ratio * widget.strength);
    }
    return (ui.ImageFilter.shader(across), ui.ImageFilter.shader(down));
  }

  @override
  Widget build(BuildContext context) {
    final filters = _filters(context);
    final fade = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: widget.atTop ? Alignment.topCenter : Alignment.bottomCenter,
          end: widget.atTop ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            for (final alpha in const [1.0, 0.8, 0.45, 0.15, 0.0])
              widget.color.withValues(alpha: alpha * widget.strength),
          ],
          stops: const [0, 0.35, 0.65, 0.86, 1],
        ),
      ),
      child: const SizedBox.expand(),
    );
    return IgnorePointer(
      child: filters == null
          ? fade
          : ClipRect(
              child: BackdropFilter(
                filter: filters.$1,
                child: ClipRect(
                  child: BackdropFilter(filter: filters.$2, child: fade),
                ),
              ),
            ),
    );
  }
}
