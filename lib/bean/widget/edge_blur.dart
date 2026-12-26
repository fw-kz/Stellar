import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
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
  final ValueListenable<double>? topOpacity;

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
        Positioned.fill(
          child: PageShape(
            top: topInset,
            child: Stack(
              children: [
                if (top > 0)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: top,
                    child: topOpacity == null
                        ? _Edge(
                            color: shade,
                            height: top,
                            atTop: true,
                            inset: topInset,
                          )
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
            ),
          ),
        ),
      ],
    );
  }
}

/// An [EdgeBlur] whose top edge appears once the list inside has scrolled.
class ScrollEdgeBlur extends StatefulWidget {
  const ScrollEdgeBlur({
    super.key,
    required this.top,
    required this.child,
    this.topInset = 0,
    this.onScroll,
  });

  final double top;
  final double topInset;
  final ValueChanged<double>? onScroll;
  final Widget child;

  @override
  State<ScrollEdgeBlur> createState() => _ScrollEdgeBlurState();
}

class _ScrollEdgeBlurState extends State<ScrollEdgeBlur> {
  final _strength = ValueNotifier<double>(0);
  final _offsets = <int, double>{};

  @override
  void dispose() {
    _strength.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification notification) {
    final metrics = notification.metrics;
    if (metrics.axis == Axis.vertical) {
      // A page can hold one scroll view in another; either may have moved.
      _offsets[notification.depth] = metrics.pixels;
      final offset = _offsets.values.reduce(math.max);
      _strength.value = (offset / 24).clamp(0.0, 1.0);
      widget.onScroll?.call(offset);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: EdgeBlur(
          top: widget.top,
          topInset: widget.topInset,
          topOpacity: _strength,
          child: widget.child,
        ),
      );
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
  ui.FragmentShader? _shader;

  @override
  void initState() {
    super.initState();
    _shader = EdgeBlur._program?.fragmentShader();
  }

  @override
  void dispose() {
    _shader?.dispose();
    super.dispose();
  }

  ui.ImageFilter? _filter(BuildContext context) {
    final shader = _shader;
    if (shader == null) return null;
    final ratio = MediaQuery.devicePixelRatioOf(context);
    final screen = View.of(context).physicalSize.height;
    final length = widget.height * ratio;
    // Where the blur is strongest and where it has faded away.
    final start = widget.inset * ratio;
    shader
      ..setFloat(2, widget.atTop ? start : screen)
      ..setFloat(3, widget.atTop ? start + length : screen - length)
      ..setFloat(4, 13 * ratio * widget.strength);
    return ui.ImageFilter.shader(shader);
  }

  @override
  Widget build(BuildContext context) {
    final filter = _filter(context);
    final fade = DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: widget.atTop ? Alignment.topCenter : Alignment.bottomCenter,
          end: widget.atTop ? Alignment.bottomCenter : Alignment.topCenter,
          colors: [
            // The top stays dark for longer, since a title sits on it.
            for (final alpha in widget.atTop
                ? const [1.0, 0.95, 0.82, 0.35, 0.0]
                : const [1.0, 0.8, 0.45, 0.15, 0.0])
              widget.color.withValues(alpha: alpha * widget.strength),
          ],
          stops: widget.atTop
              ? const [0, 0.4, 0.68, 0.87, 1]
              : const [0, 0.35, 0.65, 0.86, 1],
        ),
      ),
      child: const SizedBox.expand(),
    );
    return IgnorePointer(
      child: filter == null
          ? fade
          : ClipRect(
              child: BackdropFilter(filter: filter, child: fade),
            ),
    );
  }
}
