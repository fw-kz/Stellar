import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/glass.dart';

/// A round button of clear glass on the picture.
class PlayerGlassCircle extends StatelessWidget {
  const PlayerGlassCircle({
    super.key,
    required this.label,
    required this.size,
    required this.onPressed,
    required this.child,
  });

  final String label;
  final double size;
  final VoidCallback onPressed;
  final Widget child;

  @override
  Widget build(BuildContext context) => GlassPress(
        label: label,
        onPressed: onPressed,
        child: Glass(
          style: GlassStyle.clear,
          child: SizedBox.square(
            dimension: size,
            child: Center(child: child),
          ),
        ),
      );
}

/// Several [PlayerGlassAction]s on one piece of clear glass.
class PlayerGlassCapsule extends StatelessWidget {
  const PlayerGlassCapsule({
    super.key,
    required this.height,
    required this.children,
  });

  final double height;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Glass(
        style: GlassStyle.clear,
        child: SizedBox(
          height: height,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      );
}

/// One of the buttons that share a piece of glass. A light spot answers the
/// finger, since the glass itself belongs to all of them.
class PlayerGlassAction extends StatefulWidget {
  const PlayerGlassAction({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
    this.onLongPress,
    this.width = 46,
  });

  final String label;
  final VoidCallback? onPressed;
  final VoidCallback? onLongPress;
  final double width;
  final Widget child;

  @override
  State<PlayerGlassAction> createState() => _PlayerGlassActionState();
}

class _PlayerGlassActionState extends State<PlayerGlassAction> {
  bool _pressed = false;

  void _set(bool value) {
    if (mounted && _pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    return Semantics(
      button: true,
      enabled: widget.onPressed != null,
      label: widget.label,
      excludeSemantics: true,
      onTap: widget.onPressed,
      onLongPress: widget.onLongPress,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => _set(widget.onPressed != null),
        onTapCancel: () => _set(false),
        onTapUp: (_) => _set(false),
        onTap: widget.onPressed,
        onLongPress: widget.onLongPress,
        child: SizedBox(
          width: widget.width,
          height: double.infinity,
          child: Stack(
            alignment: Alignment.center,
            children: [
              Positioned.fill(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: AnimatedOpacity(
                    opacity: _pressed ? 1 : 0,
                    duration: Duration(milliseconds: _pressed ? 60 : 260),
                    child: const DecoratedBox(
                      decoration: ShapeDecoration(
                        color: Color(0x2EFFFFFF),
                        shape: StadiumBorder(),
                      ),
                    ),
                  ),
                ),
              ),
              AnimatedScale(
                scale: _pressed && !still ? 1.12 : 1,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutBack,
                child: widget.child,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
