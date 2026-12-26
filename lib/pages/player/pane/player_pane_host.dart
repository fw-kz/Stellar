import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:kazumi/bean/widget/expressive_motion.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/pages/player/controller/player_models.dart';
import 'package:kazumi/pages/player/controller/player_panel_controller.dart';
import 'package:kazumi/pages/player/pane/pane.dart';
import 'package:mobx/mobx.dart' show ReactionDisposer, reaction;

/// Opens the panes over the picture, each out of the button it belongs to.
///
/// The picture isn't dimmed, so that a choice can be judged at once. A tap
/// beside the pane closes it.
class PlayerPaneHost extends StatefulWidget {
  const PlayerPaneHost({
    super.key,
    required this.panel,
    required this.builder,
    this.disableAnimations = false,
  });

  final PlayerPanelController panel;
  final Widget Function(PlayerPane pane) builder;
  final bool disableAnimations;

  @override
  State<PlayerPaneHost> createState() => _PlayerPaneHostState();
}

class _PlayerPaneHostState extends State<PlayerPaneHost>
    with SingleTickerProviderStateMixin {
  static const _width = 348.0;
  static const _edge = 10.0;
  static const _radius = 36.0;
  static final _spring = SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 400),
    bounce: 0.16,
  );

  late final AnimationController _shown =
      AnimationController.unbounded(vsync: this);
  late final ReactionDisposer _listener;

  /// Stays until the pane is out of sight.
  PlayerPane? _pane;

  bool get _still =>
      widget.disableAnimations || MediaQuery.disableAnimationsOf(context);

  @override
  void initState() {
    super.initState();
    _listener = reaction(
      (_) => widget.panel.pane,
      // The player closes its pane when it is taken down, in mid-frame.
      (pane) => runOutsideBuild(() {
        if (mounted) _show(pane);
      }),
    );
  }

  @override
  void dispose() {
    _listener();
    _shown.dispose();
    final panel = widget.panel;
    if (panel.pane != null) runOutsideBuild(() => panel.pane = null);
    super.dispose();
  }

  void _show(PlayerPane? pane) {
    if (pane != null) {
      setState(() => _pane = pane);
      if (_still) {
        _shown.value = 1;
      } else {
        _shown.animateWith(
          SpringSimulation(_spring, _shown.value, 1, 0, snapToEnd: true),
        );
      }
    } else if (_pane != null) {
      setState(() {});
      unawaited(_leave());
    }
  }

  Future<void> _leave() async {
    if (_still) {
      _shown.value = 0;
    } else {
      try {
        await _shown
            .animateTo(
              0,
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeInCubic,
            )
            .orCancel;
      } on TickerCanceled {
        return;
      }
    }
    if (mounted && widget.panel.pane == null) setState(() => _pane = null);
  }

  void _close() => widget.panel.pane = null;

  /// Where the middle of the button is: across the pane from -1 to 1, and in
  /// points from the edge that the pane grows out of.
  static ({double x, double y}) _originOf(PlayerPane pane) => switch (pane) {
        PlayerPane.upscaling => (x: -0.385, y: -82),
        PlayerPane.speed => (x: -0.12, y: -82),
        PlayerPane.episodes => (x: 0.51, y: -82),
        PlayerPane.options => (x: 0.78, y: 27),
      };

  @override
  Widget build(BuildContext context) {
    final pane = _pane;
    if (pane == null) return const SizedBox.shrink();
    final fromTop = pane == PlayerPane.options;
    final origin = _originOf(pane);
    final safe = MediaQuery.paddingOf(context);
    final right = math.max(safe.right, 12.0);
    return IgnorePointer(
      ignoring: widget.panel.pane == null,
      child: Stack(
        children: [
          Positioned.fill(
            child: ModalBarrier(
              onDismiss: _close,
              semanticsLabel: 'Close options',
            ),
          ),
          Positioned.fill(
            left: math.max(safe.left, 12),
            top: _edge,
            right: right,
            bottom: _edge,
            child: Align(
              alignment: fromTop ? Alignment.topRight : Alignment.bottomRight,
              child: AnimatedBuilder(
                animation: _shown,
                builder: (context, child) => Transform.scale(
                  scale: math.max(_shown.value, 0.02),
                  alignment: Alignment(origin.x, fromTop ? -1 : 1),
                  origin: Offset(0, origin.y),
                  child: child,
                ),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _width),
                  child: Glass(
                    style: GlassStyle.pane,
                    radius: _radius,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(_radius),
                      child: FadeTransition(
                        opacity: _shown.drive(_Fade()),
                        child: _content(pane),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _content(PlayerPane pane) => MediaQuery(
        // The pane already keeps clear of the edges of the screen.
        data: MediaQuery.of(context).copyWith(
          padding: EdgeInsets.zero,
          viewPadding: EdgeInsets.zero,
          disableAnimations: _still,
        ),
        child: Theme(
          data: paneTheme(Theme.of(context)),
          child: Semantics(
            scopesRoute: true,
            explicitChildNodes: true,
            child: PaneNavigator(
              key: ValueKey(pane),
              onClose: _close,
              child: widget.builder(pane),
            ),
          ),
        ),
      );
}

/// What is on the glass follows once the glass has a shape. The glass itself
/// can't fade.
class _Fade extends Animatable<double> {
  @override
  double transform(double t) => ((t - 0.35) / 0.5).clamp(0.0, 1.0);
}
