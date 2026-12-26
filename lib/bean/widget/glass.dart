import 'dart:ui' as ui;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/utils/theme.dart';

/// Regular glass stays readable over anything, clear glass suits the controls
/// on a video, a pane is darker for the rows of text on it, and a lens leaves
/// what is under it sharp.
enum GlassStyle {
  regular,
  clear,
  pane,
  lens;

  /// White symbols and text on a video need dark glass in a light app too.
  bool get _alwaysDark => this == clear || this == pane;
}

/// Which glass this device gets:
///
/// * iOS 26 and later: Apple's own Liquid Glass, hosted natively.
/// * Everything else: [RenderShaderGlass], which bends the real background.
/// * No shader support: a plain frosted panel.
abstract final class GlassSupport {
  static ui.FragmentProgram? _program;

  static bool get native => PlatformVersion.shouldUseNativeGlass;

  /// Call once before the first frame.
  static Future<void> load() async {
    if (native || !ui.ImageFilter.isShaderFilterSupported) return;
    try {
      _program = await ui.FragmentProgram.fromAsset(
        'shaders/liquid_glass.frag',
      );
    } catch (e) {
      KazumiLogger().w(
        'Glass: shader unavailable, using frosted panels',
        error: e,
      );
    }
  }
}

/// A piece of glass behind [child], as large as the child.
class Glass extends StatelessWidget {
  const Glass({
    super.key,
    required this.child,
    this.radius,
    this.style = GlassStyle.regular,
  });

  final Widget child;

  /// Corner radius; a capsule when null.
  final double? radius;
  final GlassStyle style;

  @override
  Widget build(BuildContext context) {
    final content = Material(type: MaterialType.transparency, child: child);
    if (GlassSupport.native) {
      return LiquidGlassContainer(
        autoHideOnModal: false,
        config: LiquidGlassConfig(
          effect: switch (style) {
            GlassStyle.regular || GlassStyle.pane => CNGlassEffect.regular,
            GlassStyle.clear || GlassStyle.lens => CNGlassEffect.clear,
          },
          shape: radius == null
              ? CNGlassEffectShape.capsule
              : CNGlassEffectShape.rect,
          cornerRadius: radius,
          appearance: style._alwaysDark
              ? CNGlassAppearance.dark
              : CNGlassAppearance.adaptive,
          // Keeps white symbols readable over a bright picture.
          tint: switch (style) {
            GlassStyle.clear => const Color(0x40000000),
            GlassStyle.pane => const Color(0x66000000),
            _ => chosenAccent()?.withValues(alpha: 0.14),
          },
        ),
        child: content,
      );
    }
    final dark =
        style._alwaysDark || Theme.of(context).brightness == Brightness.dark;
    final program = GlassSupport._program;
    // Increase Contrast asks for solid surfaces.
    if (program == null || MediaQuery.highContrastOf(context)) {
      return _Frosted(
        radius: radius,
        dark: dark,
        solid: MediaQuery.highContrastOf(context),
        child: content,
      );
    }
    return _ShaderGlass(
      program: program,
      radius: radius ?? double.infinity,
      style: style,
      dark: dark,
      child: content,
    );
  }
}

/// A round glass button. On iOS 26 and later it is a system button, with
/// Apple's press animation and SF Symbol.
class GlassIconButton extends StatelessWidget {
  const GlassIconButton({
    super.key,
    required this.icon,
    required this.symbol,
    required this.label,
    required this.onPressed,
    this.size = 44,
  });

  final IconData icon;

  /// SF Symbol name, for the native button.
  final String symbol;
  final String label;
  final VoidCallback? onPressed;
  final double size;

  @override
  Widget build(BuildContext context) {
    if (GlassSupport.native) {
      return CNButton.icon(
        icon: CNSymbol(
          symbol,
          size: size * SFIcon.buttonScale,
          weight: CNSymbolWeight.semibold,
        ),
        semanticLabel: label,
        onPressed: onPressed,
        tint: Theme.of(context).colorScheme.onSurface,
        config: CNButtonConfig(
          style: CNButtonStyle.glass,
          minHeight: size,
          width: size,
        ),
      );
    }
    return GlassPress(
      onPressed: onPressed,
      label: label,
      child: Glass(
        child: SizedBox.square(
          dimension: size,
          child: SFIcon(
            icon,
            size: size * 0.48,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
      ),
    );
  }

  /// The back button used by every page.
  static Widget back(VoidCallback onPressed) => GlassIconButton(
    icon: SF.back,
    symbol: 'chevron.left',
    label: 'Back',
    onPressed: onPressed,
  );
}

/// A drawing of a round glass button, for where the system's own can't be.
class GlassStill extends StatelessWidget {
  const GlassStill({super.key, required this.icon, required this.size});

  final IconData icon;
  final double size;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const ShapeDecoration(
      color: Color(0x29FFFFFF),
      shape: CircleBorder(
        side: BorderSide(color: Color(0x1FFFFFFF), width: 0.5),
      ),
    ),
    child: SFIcon.onButton(icon, size: size, color: Colors.white),
  );
}

/// Swells slightly under a finger, as interactive glass does.
class GlassPress extends StatefulWidget {
  const GlassPress({
    super.key,
    required this.onPressed,
    required this.label,
    required this.child,
  });

  final VoidCallback? onPressed;
  final String label;
  final Widget child;

  @override
  State<GlassPress> createState() => _GlassPressState();
}

class _GlassPressState extends State<GlassPress> {
  bool _pressed = false;

  void _set(bool value) {
    if (mounted && _pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.onPressed != null,
    label: widget.label,
    excludeSemantics: true,
    onTap: widget.onPressed,
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (_) => _set(widget.onPressed != null),
      onTapCancel: () => _set(false),
      onTapUp: (_) => _set(false),
      onTap: widget.onPressed,
      child: AnimatedScale(
        scale: _pressed && !MediaQuery.disableAnimationsOf(context) ? 1.1 : 1,
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    ),
  );
}

/// The main Play action: solid white, or the show's own light colour.
class PlayPill extends StatelessWidget {
  const PlayPill({
    super.key,
    required this.onPressed,
    this.label = 'Play',
    this.icon = SF.play,
    this.color = Colors.white,
  });

  final VoidCallback onPressed;
  final String label;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) => FilledButton.icon(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      backgroundColor: color,
      foregroundColor: inkOn(color),
      minimumSize: const Size(132, 50),
      padding: const EdgeInsets.symmetric(horizontal: 26),
      shape: const StadiumBorder(),
      textStyle: Theme.of(context).textTheme.titleMedium,
    ),
    icon: SFIcon(icon, size: 26),
    label: Text(label),
  );
}

class _Frosted extends StatelessWidget {
  const _Frosted({
    required this.radius,
    required this.dark,
    required this.solid,
    required this.child,
  });

  final double? radius;
  final bool dark;
  final bool solid;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(radius ?? 1000);
    final tint = dark ? const Color(0xFF1C1C1E) : const Color(0xFFF2F2F7);
    return ClipRRect(
      borderRadius: corners,
      child: BackdropFilter(
        enabled: !solid,
        filter: ui.ImageFilter.blur(sigmaX: 20, sigmaY: 20),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: solid ? tint : tint.withValues(alpha: 0.6),
            borderRadius: corners,
            border: Border.all(color: const Color(0x40FFFFFF), width: 0.5),
          ),
          child: child,
        ),
      ),
    );
  }
}

class _ShaderGlass extends SingleChildRenderObjectWidget {
  const _ShaderGlass({
    required this.program,
    required this.radius,
    required this.style,
    required this.dark,
    super.child,
  });

  final ui.FragmentProgram program;
  final double radius;
  final GlassStyle style;
  final bool dark;

  @override
  RenderShaderGlass createRenderObject(BuildContext context) =>
      RenderShaderGlass(
        shader: program.fragmentShader(),
        radius: radius,
        style: style,
        dark: dark,
      );

  @override
  void updateRenderObject(BuildContext context, RenderShaderGlass object) {
    object
      ..radius = radius
      ..style = style
      ..dark = dark;
  }
}

/// Draws its background softened and bent through `liquid_glass.frag`, then
/// its child on top.
class RenderShaderGlass extends RenderProxyBox {
  RenderShaderGlass({
    required ui.FragmentShader shader,
    required double radius,
    required GlassStyle style,
    required bool dark,
  }) : _shader = shader,
       _radius = radius,
       _style = style,
       _dark = dark;

  final ui.FragmentShader _shader;
  final _clip = LayerHandle<ClipRRectLayer>();
  final _glass = LayerHandle<_GlassLayer>();

  double _radius;
  set radius(double value) {
    if (value == _radius) return;
    _radius = value;
    markNeedsPaint();
  }

  GlassStyle _style;
  set style(GlassStyle value) {
    if (value == _style) return;
    _style = value;
    markNeedsPaint();
  }

  bool _dark;
  set dark(bool value) {
    if (value == _dark) return;
    _dark = value;
    markNeedsPaint();
  }

  @override
  bool get alwaysNeedsCompositing => true;

  @override
  void paint(PaintingContext context, Offset offset) {
    if (size.isEmpty) {
      _clip.layer = null;
      _glass.layer = null;
      return;
    }
    final radius = _radius.clamp(0.0, size.shortestSide / 2);
    _clip.layer = context.pushClipRRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      RRect.fromRectAndRadius(Offset.zero & size, Radius.circular(radius)),
      (context, offset) {
        final layer = _glass.layer ??= _GlassLayer(_shader);
        layer
          ..rect = offset & size
          ..radius = radius
          ..style = _style
          ..dark = _dark;
        context.pushLayer(layer, super.paint, offset);
      },
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    _glass.layer = null;
    _shader.dispose();
    super.dispose();
  }
}

/// Works out where the glass is on screen as each frame is assembled, so it
/// stays right while pages slide or lists scroll without repainting it.
class _GlassLayer extends ContainerLayer {
  _GlassLayer(this.shader);

  final ui.FragmentShader shader;
  Rect rect = Rect.zero;
  double radius = 0;
  GlassStyle style = GlassStyle.regular;
  bool dark = true;
  ui.EngineLayer? _lens;

  @override
  bool get alwaysNeedsAddToScene => true;

  Rect _onScreen() {
    final transform = Matrix4.identity();
    Layer child = this;
    for (var ancestor = parent; ancestor != null; ancestor = ancestor.parent) {
      final step = Matrix4.identity();
      ancestor.applyTransform(child, step);
      transform.setFrom(step.multiplied(transform));
      child = ancestor;
    }
    return MatrixUtils.transformRect(transform, rect);
  }

  @override
  void addToScene(ui.SceneBuilder builder) {
    final screen = _onScreen();
    final pixel = screen.width / rect.width;
    final half = screen.shortestSide / 2;
    // Hidden or collapsed: nothing to bend.
    if (!pixel.isFinite || pixel <= 0 || half < 1) {
      addChildrenToScene(builder);
      return;
    }
    final clear = style == GlassStyle.clear || style == GlassStyle.lens;
    final tint = switch (style) {
      GlassStyle.pane => 0.04,
      _ => dark ? 0.09 : 0.96,
    };
    final values = [
      screen.center.dx,
      screen.center.dy,
      screen.width / 2,
      screen.height / 2,
      radius * pixel,
      ((clear ? 18.0 : 14.0) * pixel).clamp(1.0, half),
      (clear ? 26.0 : 20.0) * pixel,
      pixel,
      tint,
      tint,
      tint + 0.01,
      switch (style) {
        GlassStyle.regular => dark ? 0.42 : 0.55,
        GlassStyle.clear => 0.26,
        GlassStyle.pane => 0.62,
        GlassStyle.lens => 0.0,
      },
      clear ? 1.1 : 1.5,
    ];
    for (var i = 0; i < values.length; i++) {
      // The engine fills the first two floats with the backdrop's size.
      shader.setFloat(i + 2, values[i]);
    }
    if (style != GlassStyle.lens) {
      final blur = clear ? 1.2 : 7.0;
      engineLayer = builder.pushBackdropFilter(
        ui.ImageFilter.blur(
          sigmaX: blur,
          sigmaY: blur,
          tileMode: ui.TileMode.mirror,
        ),
        oldLayer: engineLayer as ui.BackdropFilterEngineLayer?,
      );
      builder.pop();
    }
    _lens?.dispose();
    _lens = builder.pushBackdropFilter(ui.ImageFilter.shader(shader));
    addChildrenToScene(builder);
    builder.pop();
  }

  @override
  void dispose() {
    _lens?.dispose();
    _lens = null;
    super.dispose();
  }
}
