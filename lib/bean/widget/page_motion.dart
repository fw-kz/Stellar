import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_modular/flutter_modular.dart';

/// Moves between pages as Apple's own apps do: in one piece, on a short
/// spring, and following a finger from the left edge.
enum PageMotion implements PageTransition {
  /// Grows out of the [ZoomCard] that was tapped and shrinks back into it.
  /// Without one it slides in from the right.
  push,

  /// Fades in place, for a page that acts as a tab.
  fade;

  /// By now a page has finished opening or closing. Work that would cost the
  /// movement a frame can wait for this long.
  static const settled = Duration(milliseconds: 450);

  static final _opening = SpringDescription.withDurationAndBounce(
      duration: const Duration(milliseconds: 360));
  static final _closing = SpringDescription.withDurationAndBounce(
      duration: const Duration(milliseconds: 320));

  @override
  Page<void> buildPage(LocalKey key, Widget child) =>
      _MotionPage(key: key, motion: this, child: child);
}

class _MotionPage extends Page<void> {
  const _MotionPage({
    required super.key,
    required this.motion,
    required this.child,
  });

  final PageMotion motion;
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) {
    final card = ZoomCard._next;
    ZoomCard._next = null;
    // Reduce Motion asks for fades.
    final still = MediaQuery.disableAnimationsOf(context);
    return _MotionRoute(
      this,
      motion: still ? PageMotion.fade : motion,
      origin: still || card?._box == null ? null : _Origin(card!),
    );
  }
}

/// A card that grows into the page it opens.
class ZoomCard extends StatefulWidget {
  const ZoomCard({
    super.key,
    required this.child,
    required this.radius,
    this.border,
    this.shadow,
    this.face,
  });

  /// Has to fill any size it is given, as the card changes shape on the way.
  final Widget child;
  final double radius;

  /// Colour of the thin line around the card.
  final Color? border;
  final BoxShadow? shadow;

  /// Stands in for [child] on the way, when that can't be drawn twice.
  final WidgetBuilder? face;

  static const _line = 0.6;
  static _ZoomCardState? _next;

  /// Runs [push], which opens a page, and lets that page grow out of the
  /// first card below [context].
  static void open(BuildContext context, VoidCallback push) {
    _ZoomCardState? card;
    void find(Element element) {
      if (card != null) return;
      if (element is StatefulElement && element.state is _ZoomCardState) {
        card = element.state as _ZoomCardState;
      } else {
        element.visitChildren(find);
      }
    }

    context.visitChildElements(find);
    _next = card;
    // Only a page that opens right away belongs to the card.
    WidgetsBinding.instance
      ..addPostFrameCallback((_) {
        if (_next == card) _next = null;
      })
      ..ensureVisualUpdate();
    push();
  }

  /// For the page that [context] is on: 0 as long as the card can be seen, 1
  /// once the page is open. Native buttons can't be drawn under the card, so
  /// they fade in with this.
  static Animation<double> openedOf(BuildContext context) =>
      _Carrier.of(context)?._opened ?? kAlwaysCompleteAnimation;

  @override
  State<ZoomCard> createState() => _ZoomCardState();
}

class _ZoomCardState extends State<ZoomCard> {
  /// How many pages have the card. Its place stays empty until all are back.
  int _lent = 0;

  void _lend(int change) {
    if (mounted) setState(() => _lent += change);
  }

  RenderBox? get _box {
    if (!mounted) return null;
    final box = context.findRenderObject();
    return box is RenderBox && box.attached && box.hasSize ? box : null;
  }

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(widget.radius);
    return Opacity(
      opacity: _lent > 0 ? 0 : 1,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: corners,
          boxShadow: [?widget.shadow],
        ),
        child: DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: corners,
            border: widget.border == null
                ? null
                : Border.all(color: widget.border!, width: ZoomCard._line),
          ),
          child: ClipRRect(borderRadius: corners, child: widget.child),
        ),
      ),
    );
  }
}

/// What a page keeps of the card it grew from.
class _Origin {
  _Origin(this.state)
      : card = state.widget,
        size = state._box!.size,
        face = InheritedTheme.captureAll(
          state.context,
          switch (state.widget.face) {
            final face? => Builder(builder: face),
            null => state.widget.child,
          },
        );

  final _ZoomCardState state;
  final ZoomCard card;
  final Size size;
  final Widget face;
  Rect _place = Rect.zero;

  /// Where the card is, or last was, on [page].
  Rect placeOn(RenderBox page) {
    if (state._box case final box?) {
      _place = page.globalToLocal(box.localToGlobal(Offset.zero)) & box.size;
    }
    return _place;
  }
}

/// How a page is drawn at one moment.
class _Frame {
  const _Frame(this.rect, {this.flight = 1, this.opacity = 1});

  final Rect rect;

  /// 0 is the card, 1 the whole page.
  final double flight;
  final double opacity;

  static _Frame lerp(_Frame a, _Frame b, double t) => _Frame(
        Rect.lerp(a.rect, b.rect, t)!,
        flight: lerpDouble(a.flight, b.flight, t)!,
        opacity: lerpDouble(a.opacity, b.opacity, t)!.clamp(0.0, 1.0),
      );
}

class _MotionRoute extends PageRoute<void> {
  _MotionRoute(
    _MotionPage page, {
    required PageMotion motion,
    required _Origin? origin,
  })  : _motion = motion,
        _origin = origin,
        _lender = origin?.state,
        _child = page.child,
        super(settings: page);

  /// The first page given for this route. Its address and arguments never
  /// change, so taking later copies would only rebuild it for nothing.
  final Widget _child;
  final PageMotion _motion;

  _Origin? _origin;
  _ZoomCardState? _lender;
  double? _pictureHeight;

  Route<Object?>? _next;

  /// A drag that takes the page along: from the left edge to the right, or
  /// from the top of the page down. Where it began and where it is.
  ({Offset start, Offset at, Axis axis})? _finger;

  /// Which way the page was last dragged, if it was.
  Axis? _swiped;

  /// Where the current movement set off, when that wasn't one of the ends.
  ({_Frame frame, double value})? _from;
  bool _leaving = false;
  double _velocity = 0;

  @override
  bool get maintainState => true;

  @override
  Color? get barrierColor => null;

  @override
  String? get barrierLabel => null;

  @override
  Duration get transitionDuration => PageMotion.settled;

  @override
  Simulation createSimulation({required bool forward}) {
    final velocity = _velocity;
    _velocity = 0;
    return _Arrival(
      forward ? PageMotion._opening : PageMotion._closing,
      controller!.value,
      forward ? 1 : 0,
      velocity,
    );
  }

  @override
  void install() {
    super.install();
    // The page covers the card from its first frame, so that can go now.
    WidgetsBinding.instance.addPostFrameCallback((_) => _lender?._lend(1));
    animation!.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _from = null;
        _swiped = null;
      } else if (status == AnimationStatus.dismissed && _leaving) {
        _returnCard();
      }
    });
  }

  void _returnCard() {
    _lender?._lend(-1);
    _lender = null;
  }

  @override
  bool didPop(void result) {
    if (_finger != null) navigator!.didStopUserGesture();
    _setOff(leaving: true);
    return super.didPop(result);
  }

  @override
  void didChangeNext(Route<dynamic>? nextRoute) {
    _next = nextRoute;
    super.didChangeNext(nextRoute);
  }

  @override
  void didPopNext(Route<dynamic> nextRoute) {
    _next = nextRoute;
    super.didPopNext(nextRoute);
  }

  @override
  void dispose() {
    // Taken away without closing, as when another tab is chosen.
    WidgetsBinding.instance.addPostFrameCallback((_) => _returnCard());
    super.dispose();
  }

  @override
  Widget buildPage(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation) =>
      Semantics(scopesRoute: true, explicitChildNodes: true, child: _child);

  @override
  Widget buildTransitions(BuildContext context, Animation<double> animation,
          Animation<double> secondaryAnimation, Widget child) =>
      _Moving(route: this, value: animation.value, child: child);

  // Where the page is.

  RenderBox? get _screen =>
      navigator?.context.findRenderObject() as RenderBox?;

  /// Empty until the first page of all has been laid out.
  Size get _size => switch (_screen) {
        final screen? when screen.hasSize => screen.size,
        _ => Size.zero,
      };

  _Frame get _frame {
    final full = Offset.zero & _size;
    if (_finger case (:final start, :final at, :final axis)?) {
      final along = _along;
      if (_origin == null) {
        return _Frame(full.shift(switch (axis) {
          Axis.horizontal => Offset(along * _size.width, 0),
          Axis.vertical => Offset(0, along * _size.height),
        }));
      }
      // Shrinks as it is pulled away, and stays under the finger.
      final scale =
          1 - 0.4 * Curves.easeOutSine.transform(along.clamp(0.0, 1.0));
      final (x, y) = switch (axis) {
        Axis.horizontal => (start.dx + along * _size.width, at.dy),
        Axis.vertical => (at.dx, start.dy + along * _size.height),
      };
      return _Frame(Rect.fromLTWH(
        x - start.dx * scale,
        y - start.dy * scale,
        _size.width * scale,
        _size.height * scale,
      ));
    }

    final value = animation!.value;
    final open = _Frame(full);
    final closed = switch (_origin) {
      final origin? => _Frame(origin.placeOn(_screen!), flight: 0),
      null when _swiped == Axis.vertical =>
        _Frame(full.shift(Offset(0, _size.height))),
      null when _motion == PageMotion.fade && _swiped == null =>
        _Frame(full, opacity: 0),
      null => _Frame(full.shift(Offset(_size.width, 0))),
    };
    final from = _from;
    if (from == null) return _Frame.lerp(closed, open, value);
    return _leaving
        ? _Frame.lerp(closed, from.frame, value / from.value)
        : _Frame.lerp(
            from.frame, open, (value - from.value) / (1 - from.value));
  }

  double get _flight => _origin == null ? 1 : _frame.flight;
  late final Animation<double> _opened = _Opened(this);

  /// Remembers where the page is as it changes direction.
  void _setOff({required bool leaving}) {
    final value = animation!.value;
    _from = value > 0 && value < 1 ? (frame: _frame, value: value) : null;
    _finger = null;
    _leaving = leaving;
    final origin = _origin;
    if (leaving && origin != null) {
      // Without its card the page slides away.
      final there = origin.state._box != null &&
          origin.placeOn(_screen!).overlaps(Offset.zero & _size);
      _origin = there ? _Origin(origin.state) : null;
    }
  }

  /// A page sliding over this one pushes it aside a little.
  double get _aside {
    final next = _next;
    final slides = next is _MotionRoute &&
        next._origin == null &&
        next._swiped != Axis.vertical &&
        (next._motion == PageMotion.push || next._swiped != null);
    return slides ? -0.3 * _size.width * secondaryAnimation!.value : 0;
  }

  /// Height of the page's picture, which starts out in the card's shape.
  double _pictureAt(double flight, Size card) {
    final first = card.height * _size.width / card.width;
    return lerpDouble(first, _pictureHeight ?? first, flight)!;
  }

  // Swiping back.

  bool get _canSwipe =>
      isCurrent &&
      !isFirst &&
      !willHandlePopInternally &&
      popDisposition != RoutePopDisposition.doNotPop &&
      _finger == null &&
      !_leaving &&
      animation!.value > 0.9;

  /// How far the finger has taken the page, as a part of the screen.
  double get _along => switch (_finger!) {
        (:final start, :final at, axis: Axis.horizontal) =>
          math.max(0.0, at.dx - start.dx) / _size.width,
        (:final start, :final at, axis: Axis.vertical) =>
          math.max(0.0, at.dy - start.dy) / _size.height,
      };

  /// Positions are the ones on the screen.
  void _swipeStart(Offset at, Axis axis) {
    if (!_canSwipe) return;
    navigator!.didStartUserGesture();
    _swiped = axis;
    _finger = (start: at, at: at, axis: axis);
    _swipeTo(at);
  }

  void _swipeTo(Offset at) {
    final finger = _finger;
    if (finger == null) return;
    _finger = (start: finger.start, at: at, axis: finger.axis);
    // Just short of open, so that the page below stays on show.
    controller!.value = (1 - _along).clamp(0.0001, 0.9999);
  }

  /// [velocity] is in points per second.
  void _swipeEnd(Offset velocity) {
    final finger = _finger;
    if (finger == null) return;
    final (speed, enough) = switch (finger.axis) {
      Axis.horizontal => (
          velocity.dx / _size.width,
          _origin == null ? 0.5 : 0.3,
        ),
      // The screen is much longer than a thumb can pull.
      Axis.vertical => (velocity.dy / _size.height, 0.18),
    };
    final heading = 1 - animation!.value + speed * 0.35;
    _velocity = (-speed).clamp(-8.0, 8.0);
    if (heading > enough) navigator!.pop();
    if (_finger == null) return;
    navigator!.didStopUserGesture();
    _setOff(leaving: false);
    controller!.animateWith(createSimulation(forward: true));
  }
}

class _Opened extends Animation<double> with AnimationWithParentMixin<double> {
  _Opened(this.route);

  final _MotionRoute route;

  @override
  Animation<double> get parent => route.animation!;

  @override
  double get value => (route._flight * 2 - 1).clamp(0.0, 1.0);
}

/// A spring that is done as soon as it gets there.
class _Arrival extends Simulation {
  _Arrival(SpringDescription spring, this._start, this._end, double velocity)
      : _spring = SpringSimulation(spring, _start, _end, velocity,
            tolerance: const Tolerance(distance: 0.0008, velocity: 0.04));

  final double _start;
  final double _end;
  final SpringSimulation _spring;
  double? _late;

  /// Building the page takes longer than a frame, so the clock starts with the
  /// first one that is shown. Otherwise the movement would begin with a jump.
  double _since(double time) {
    if (time <= 0) return 0;
    return time - (_late ??= math.max(0.0, time - 1 / 60));
  }

  bool _there(double time) {
    if (_spring.isDone(time)) return true;
    final x = _spring.x(time);
    return _start < _end ? x >= _end : x <= _end;
  }

  @override
  double x(double time) {
    final since = _since(time);
    return _there(since) ? _end : _spring.x(since);
  }

  @override
  double dx(double time) {
    final since = _since(time);
    return _there(since) ? 0 : _spring.dx(since);
  }

  @override
  bool isDone(double time) => _there(_since(time));
}

/// Draws a route's page where its frame says. The tree keeps its shape
/// throughout, because rebuilding a page on the way costs frames.
class _Moving extends StatelessWidget {
  const _Moving({required this.route, required this.value, required this.child});

  final _MotionRoute route;
  final double value;
  final Widget child;

  /// The rounding of the phone's own screen, which goes with the height of
  /// the safe area at the top.
  static double _screenRadius(BuildContext context) =>
      switch (MediaQuery.viewPaddingOf(context).top) {
        < 40 => 0,
        < 47 => 39,
        < 52 => 41,
        < 60 => 55,
        _ => 62,
      };

  @override
  Widget build(BuildContext context) {
    final size = route._size;
    final frame = route._frame;
    final rect = frame.rect;
    final origin = route._origin;
    final moving = rect != Offset.zero & size;
    // The page is laid out at full size and drawn smaller.
    final scale = moving ? rect.width / size.width : 1.0;
    final height = moving ? rect.height / scale : null;
    final screenRadius = _screenRadius(context);
    final radius = !moving
        ? 0.0
        : lerpDouble(origin?.card.radius ?? screenRadius, screenRadius,
                frame.flight)! /
            scale;
    final shape = height == null ? null : _Shape(height, radius);
    // The card's look gives way to the page's during the first half.
    final asCard = origin == null
        ? 0.0
        : 1 - Curves.easeInOut.transform((frame.flight * 2).clamp(0.0, 1.0));
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shade = origin != null ? 0.5 : dark ? 0.3 : 0.12;
    final face =
        origin == null ? 0.0 : route._pictureAt(frame.flight, origin.size);

    return Stack(
      fit: StackFit.expand,
      children: [
        IgnorePointer(
          child: ColoredBox(
            color: Colors.black.withValues(alpha: moving ? shade * value : 0),
          ),
        ),
        Transform(
          transform: Matrix4.translationValues(
              rect.left + route._aside, rect.top, 0)
            ..scaleByDouble(scale, scale, 1, 1),
          child: Opacity(
            opacity: frame.opacity,
            child: ClipRRect(
              clipBehavior: moving ? Clip.antiAlias : Clip.none,
              clipper: shape,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  _ShapeScope(
                    shape: shape,
                    child: _Carrier(route: route, child: child),
                  ),
                  if (origin != null && asCard > 0) ...[
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      height: face,
                      child: _Face(
                        origin: origin,
                        opacity: asCard,
                        width: size.width,
                        // The page already shows below it.
                        melting: height == null
                            ? 0
                            : (2 * (height - face) / face).clamp(0.0, 0.4),
                      ),
                    ),
                    if (origin.card.border case final border?)
                      Positioned(
                        left: 0,
                        right: 0,
                        top: 0,
                        height: height,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(radius),
                              border: Border.all(
                                color:
                                    border.withValues(alpha: border.a * asCard),
                                width: ZoomCard._line / scale,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
        Positioned(
          left: 0,
          top: 0,
          bottom: 0,
          width: 24,
          child: _BackSwipe(route),
        ),
      ],
    );
  }
}

/// The card, laid out at its own width and drawn as wide as the page.
class _Face extends StatelessWidget {
  const _Face({
    required this.origin,
    required this.opacity,
    required this.width,
    required this.melting,
  });

  final _Origin origin;
  final double opacity;
  final double width;

  /// How much of the lower part runs out into the page, from 0 to 1.
  final double melting;

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: ExcludeSemantics(
          child: ShaderMask(
            blendMode: BlendMode.dstIn,
            shaderCallback: (bounds) => LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                Colors.white.withValues(alpha: opacity),
                Colors.white.withValues(alpha: opacity),
                Colors.white.withValues(alpha: melting == 0 ? opacity : 0),
              ],
              stops: [0, 1 - melting, 1],
            ).createShader(bounds),
            child: LayoutBuilder(
              builder: (_, box) => FittedBox(
                fit: BoxFit.fill,
                child: SizedBox(
                  width: origin.size.width,
                  height: box.maxHeight * origin.size.width / width,
                  child: origin.face,
                ),
              ),
            ),
          ),
        ),
      );
}

/// The outline of a page while it moves, measured on the page itself.
class _Shape extends CustomClipper<RRect> {
  const _Shape(this.height, this.radius, {this.top = 0});

  final double height;
  final double radius;

  /// How far down the page the part that is cut begins.
  final double top;

  _Shape from(double top) => _Shape(height, radius, top: top);

  @override
  RRect getClip(Size size) => RRect.fromLTRBR(
      0, -top, size.width, height - top, Radius.circular(radius));

  @override
  bool shouldReclip(_Shape old) =>
      height != old.height || radius != old.radius || top != old.top;
}

class _ShapeScope extends InheritedWidget {
  const _ShapeScope({required this.shape, required super.child});

  final _Shape? shape;

  @override
  bool updateShouldNotify(_ShapeScope old) {
    final (now, before) = (shape, old.shape);
    return now == null || before == null
        ? now != before
        : now.shouldReclip(before);
  }
}

/// Cuts [child] to the page's shape once more while the page moves. Whatever
/// blurs what is behind it needs this, because by then the engine can have
/// lost the page's own corners.
/// https://github.com/flutter/flutter/issues/162172
class PageShape extends StatelessWidget {
  const PageShape({super.key, this.top = 0, required this.child});

  /// How far below the top of the page [child] begins. It reaches the page's
  /// other three sides.
  final double top;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final shape =
        context.dependOnInheritedWidgetOfExactType<_ShapeScope>()?.shape;
    return ClipRRect(
      clipBehavior: shape == null ? Clip.none : Clip.antiAlias,
      clipper: shape?.from(top),
      child: child,
    );
  }
}

/// Lets a page find the route it is on.
class _Carrier extends InheritedWidget {
  const _Carrier({required this.route, required super.child});

  final _MotionRoute route;

  static _MotionRoute? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Carrier>()?.route;

  @override
  bool updateShouldNotify(_Carrier old) => route != old.route;
}

/// The picture at the top of a page that can grow out of a [ZoomCard]. On the
/// way it takes the card's shape, so that both show exactly the same thing.
class ZoomPicture extends StatelessWidget {
  const ZoomPicture({super.key, required this.builder});

  /// Fills [size]. The card's size is given when there was one, as its picture
  /// is ready at once.
  final Widget Function(BuildContext context, Size size, Size? card) builder;

  @override
  Widget build(BuildContext context) {
    final route = _Carrier.of(context);
    return LayoutBuilder(
      builder: (context, box) {
        final size = box.biggest;
        final card = route?._origin?.size;
        if (route == null || card == null) return builder(context, size, null);
        route._pictureHeight = size.height;
        return AnimatedBuilder(
          animation: route.animation!,
          builder: (context, _) {
            final height = route._pictureAt(route._flight, card);
            return OverflowBox(
              alignment: Alignment.topCenter,
              minHeight: height,
              maxHeight: height,
              child: builder(context, Size(size.width, height), card),
            );
          },
        );
      },
    );
  }
}

class _BackSwipe extends StatefulWidget {
  const _BackSwipe(this.route);

  final _MotionRoute route;

  @override
  State<_BackSwipe> createState() => _BackSwipeState();
}

class _BackSwipeState extends State<_BackSwipe> {
  late final _drag = HorizontalDragGestureRecognizer(debugOwner: this)
    ..onStart = ((details) =>
        widget.route._swipeStart(details.localPosition, Axis.horizontal))
    ..onUpdate = ((details) => widget.route._swipeTo(details.localPosition))
    ..onEnd = ((details) =>
        widget.route._swipeEnd(details.velocity.pixelsPerSecond))
    ..onCancel = (() => widget.route._swipeEnd(Offset.zero));

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (event) {
          if (widget.route._canSwipe) _drag.addPointer(event);
        },
      );
}

/// Lets a finger pull the page down to go back, as the App Store does: from
/// anywhere, as long as what is under the finger is scrolled to its top. The
/// page shrinks back into the card it grew out of, or slides away downwards.
class PullToClose extends StatefulWidget {
  const PullToClose({super.key, required this.child});

  final Widget child;

  @override
  State<PullToClose> createState() => _PullToCloseState();
}

class _PullToCloseState extends State<PullToClose> {
  late final _drag = _PullRecognizer(debugOwner: this)
    ..onStart = ((details) => _route
        ?._swipeStart(_onScreen(details.globalPosition), Axis.vertical))
    ..onUpdate =
        ((details) => _route?._swipeTo(_onScreen(details.globalPosition)))
    ..onEnd =
        ((details) => _route?._swipeEnd(details.velocity.pixelsPerSecond))
    ..onCancel = (() => _route?._swipeEnd(Offset.zero));
  _MotionRoute? _route;

  Offset _onScreen(Offset global) =>
      _route?._screen?.globalToLocal(global) ?? global;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _route = _Carrier.of(context);
  }

  @override
  void dispose() {
    _drag.dispose();
    super.dispose();
  }

  /// Whether every list under the finger rests on its first row. One that is
  /// still moving was sent there by the last flick, and the next one is often
  /// already under way.
  bool _atTop(Offset position) {
    final result = BoxHitTestResult();
    (context.findRenderObject()! as RenderBox)
        .hitTest(result, position: position);
    final touched = {for (final entry in result.path) entry.target};
    var atTop = true;
    void look(Element element) {
      if (!atTop) return;
      // A list also takes the fingers that land between its rows.
      if (element case StatefulElement(state: final ScrollableState list)
          when axisDirectionToAxis(list.axisDirection) == Axis.vertical &&
              touched.contains(list.notificationContext?.findRenderObject())) {
        final scroll = list.position;
        atTop = scroll.pixels <= scroll.minScrollExtent + 0.5 &&
            !scroll.isScrollingNotifier.value;
      }
      element.visitChildren(look);
    }

    context.visitChildElements(look);
    return atTop;
  }

  void _onDown(PointerDownEvent event) {
    final route = _route;
    if (route == null || !route._canSwipe) return;
    // The first pull only puts the keyboard away.
    final insets =
        context.getInheritedWidgetOfExactType<MediaQuery>()?.data.viewInsets;
    if (insets != null && insets.bottom > 0) return;
    if (_atTop(event.localPosition)) _drag.addPointer(event);
  }

  @override
  Widget build(BuildContext context) => Stack(
        fit: StackFit.passthrough,
        children: [
          widget.child,
          // On top, so that it hears of a finger before the lists do. The
          // first movement of a flick is often enough for them to take it.
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.translucent,
              onPointerDown: _onDown,
            ),
          ),
        ],
      );
}

/// Takes a drag that goes down before the list under it would, and leaves it
/// every other one.
class _PullRecognizer extends VerticalDragGestureRecognizer {
  _PullRecognizer({super.debugOwner});

  Offset _moved = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _moved = Offset.zero;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _moved += event.delta;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
          PointerDeviceKind pointerDeviceKind, double? deviceTouchSlop) =>
      _moved.dy > 10 && _moved.dy > 1.5 * _moved.dx.abs();
}
