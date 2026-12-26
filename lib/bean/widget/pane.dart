import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/utils/theme.dart';

/// Pages of options that follow each other in one place: on the glass over the
/// picture, or in the sheet of a phone held upright.
class PaneNavigator extends StatefulWidget {
  const PaneNavigator({super.key, required this.onClose, required this.child});

  final VoidCallback onClose;

  /// The first page.
  final Widget child;

  static PaneNavigatorState of(BuildContext context) =>
      context.findAncestorStateOfType<PaneNavigatorState>()!;

  @override
  State<PaneNavigator> createState() => PaneNavigatorState();
}

class PaneNavigatorState extends State<PaneNavigator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 280),
    value: 1,
  )..addStatusListener((status) {
      if (status.isCompleted && _leaving != null) {
        setState(() => _leaving = null);
      }
    });
  final _pages = <Widget>[];

  /// The page that was closed last, until it is out of sight.
  Widget? _leaving;
  bool _forward = true;

  void push(Widget page) {
    setState(() {
      _leaving = null;
      _forward = true;
      _pages.add(page);
    });
    _start();
  }

  void back() {
    if (_pages.isEmpty) return;
    setState(() {
      _forward = false;
      _leaving = _pages.removeLast();
    });
    _start();
  }

  void close() => widget.onClose();

  void _start() =>
      _move.forward(from: MediaQuery.disableAnimationsOf(context) ? 1 : 0);

  @override
  void dispose() {
    _move.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedSize(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : _move.duration!,
        curve: Curves.easeOutCubic,
        alignment: Alignment.topCenter,
        child: AnimatedBuilder(
          animation: _move,
          builder: (context, _) => Stack(
            children: [
              for (final (i, page)
                  in [widget.child, ..._pages, ?_leaving].indexed)
                _slot(i, page),
            ],
          ),
        ),
      );

  /// Pages under the one in front stay as they were left, out of sight.
  Widget _slot(int i, Widget page) {
    final shown = i == _pages.length;
    final passing = _move.isAnimating && i == _pages.length + (_forward ? -1 : 1);
    final t = Curves.easeOutCubic.transform(_move.value);
    final side = (shown == _forward ? 0.16 : -0.16) * (shown ? 1 - t : t);
    // Only the page in front decides how large the pane is.
    final edge = shown ? null : 0.0;
    return Positioned(
      key: ValueKey(i),
      left: edge,
      top: edge,
      right: edge,
      bottom: edge,
      child: Offstage(
        offstage: !shown && !passing,
        child: IgnorePointer(
          ignoring: !shown,
          child: Opacity(
            opacity: shown ? t : 1 - t,
            child: FractionalTranslation(
              translation: Offset(side, 0),
              child: _PaneLevel(level: i, child: page),
            ),
          ),
        ),
      ),
    );
  }
}

class _PaneLevel extends InheritedWidget {
  const _PaneLevel({required this.level, required super.child});

  final int level;

  @override
  bool updateShouldNotify(_PaneLevel old) => old.level != level;
}

/// Opens [page] in a sheet, one shade lighter than the page as Apple's are.
/// Without a [barrierColor] what is above it gets darker.
Future<void> showPaneSheet(
  BuildContext context,
  Widget page, {
  Color? barrierColor,
  double maxHeightFactor = 0.75,
}) {
  final theme = Theme.of(context);
  final dark = theme.brightness == Brightness.dark;
  return showAdaptiveBottomSheet<void>(
    context: context,
    barrierColor: barrierColor,
    maxHeightFactor: maxHeightFactor,
    coversBottom: true,
    color: dark ? AppDesign.surface : null,
    builder: (context) => Theme(
      data: dark
          ? theme.copyWith(
              colorScheme: theme.colorScheme.copyWith(
                surfaceContainerLow: const Color(0xFF2C2C2E),
                outlineVariant: const Color(0xFF3F3F42),
              ),
            )
          : theme,
      child: PaneNavigator(
        onClose: () => Navigator.of(context).pop(),
        child: page,
      ),
    ),
  );
}

/// White on dark glass, also in a light app.
ThemeData paneTheme(ThemeData base) {
  final dark = base.brightness == Brightness.dark
      ? base
      : withAppleType(buildAppTheme(Brightness.dark));
  return dark.copyWith(
    colorScheme: dark.colorScheme.copyWith(
      onSurface: Colors.white,
      onSurfaceVariant: const Color(0x99FFFFFF),
      surfaceContainerLow: const Color(0x1FFFFFFF),
      surfaceContainer: const Color(0x1FFFFFFF),
      outlineVariant: const Color(0x26FFFFFF),
      // What is chosen of a few is white with black text.
      secondaryContainer: Colors.white,
      onSecondaryContainer: Colors.black,
    ),
    textTheme: dark.textTheme
        .apply(bodyColor: Colors.white, displayColor: Colors.white),
  );
}

/// One page: a bold title with round buttons beside it, and what is below. A
/// body that scrolls leaves room at its end for the padding around it.
class PanePage extends StatelessWidget {
  const PanePage({
    super.key,
    required this.title,
    this.actions = const [],
    required this.children,
  }) : body = null;

  /// For a page that scrolls by itself.
  const PanePage.scrolling({
    super.key,
    required this.title,
    this.actions = const [],
    required Widget this.body,
  }) : children = const [];

  final String title;
  final List<PaneButton> actions;
  final List<Widget> children;
  final Widget? body;

  @override
  Widget build(BuildContext context) {
    final navigator = PaneNavigator.of(context);
    final canGoBack =
        context.dependOnInheritedWidgetOfExactType<_PaneLevel>()!.level > 0;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(canGoBack ? 10 : 22, 10, 10, 6),
          child: Row(
            children: [
              if (canGoBack)
                Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: PaneButton(
                    icon: SF.back,
                    label: 'Back',
                    onPressed: navigator.back,
                  ),
                ),
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleLarge
                        ?.copyWith(fontWeight: FontWeight.w700),
                  ),
                ),
              ),
              ...actions,
              PaneButton(
                icon: SF.close,
                label: 'Close',
                onPressed: navigator.close,
              ),
            ],
          ),
        ),
        Flexible(
          child: body ??
              SingleChildScrollView(
                padding: EdgeInsets.only(
                    bottom: 2 + MediaQuery.paddingOf(context).bottom),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: children,
                ),
              ),
        ),
      ],
    );
  }
}

/// A round button beside a page's title.
class PaneButton extends StatelessWidget {
  const PaneButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        type: MaterialType.transparency,
        child: InkResponse(
          onTap: onPressed,
          radius: 21,
          child: Padding(
            // Leaves enough room for a finger around the 34 points.
            padding: const EdgeInsets.all(4),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.onSurface.withValues(
                  alpha: colors.brightness == Brightness.dark ? 0.16 : 0.08,
                ),
                shape: BoxShape.circle,
              ),
              child: SizedBox.square(
                dimension: 34,
                child: SFIcon(icon, size: 17, color: colors.onSurface),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The grey line above a section.
class PaneHeading extends StatelessWidget {
  const PaneHeading(this.text, {super.key, this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grey = theme.colorScheme.onSurfaceVariant;
    return Padding(
      padding: const EdgeInsets.fromLTRB(30, 0, 30, 8),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                text,
                style: theme.textTheme.titleMedium?.copyWith(color: grey),
              ),
            ),
          ),
          if (action != null)
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onAction,
                child: Text(
                  action!,
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(color: theme.colorScheme.primary),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rows on one rounded card, as in Settings.
class PaneSection extends StatelessWidget {
  const PaneSection({super.key, required this.children, this.title});

  final String? title;
  final List<Widget> children;

  static const radius = 24.0;
  static const margin = EdgeInsets.fromLTRB(12, 0, 12, 12);

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (title != null) PaneHeading(title!),
          Padding(
            padding: margin,
            child: Material(
              color: Theme.of(context).colorScheme.surfaceContainerLow,
              borderRadius: BorderRadius.circular(radius),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final (i, child) in children.indexed) ...[
                    if (i > 0)
                      PaneDivider(
                        indent: child is PaneIconRow ||
                                child is PaneRow && child.icon != null
                            ? 55
                            : 18,
                      ),
                    child,
                  ],
                ],
              ),
            ),
          ),
        ],
      );
}

class PaneDivider extends StatelessWidget {
  const PaneDivider({super.key, this.indent = 18});

  final double indent;

  @override
  Widget build(BuildContext context) => Divider(
        height: 0.5,
        thickness: 0.5,
        indent: indent,
        endIndent: 18,
        color: Theme.of(context).colorScheme.outlineVariant,
      );
}

/// For a widget that builds a [PaneRow] with an icon, so that the line above it
/// starts at the title too.
abstract interface class PaneIconRow {}

/// One line: an icon, a title, a note in grey, and a check or an arrow.
class PaneRow extends StatelessWidget {
  const PaneRow({
    super.key,
    required this.title,
    required this.onPressed,
    this.icon,
    this.note,
    this.trailing,
    this.selected,
    this.leadsOn = false,
  });

  final String title;
  final VoidCallback onPressed;
  final IconData? icon;
  final String? note;
  final Widget? trailing;

  /// Null for a row that isn't one of several to choose from.
  final bool? selected;

  /// Whether another page follows.
  final bool leadsOn;

  static const minHeight = 46.0;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = theme.textTheme;
    return MergeSemantics(
      child: Semantics(
        button: true,
        selected: selected,
        inMutuallyExclusiveGroup: selected == null ? null : true,
        child: InkWell(
          onTap: onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: minHeight),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 6),
              child: Row(
                children: [
                  if (icon != null) ...[
                    SFIcon(icon, size: 24, color: colors.onSurface),
                    const SizedBox(width: 13),
                  ],
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          text.bodyLarge?.copyWith(color: colors.onSurface),
                    ),
                  ),
                  if (note != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 12),
                      child: Text(
                        note!,
                        maxLines: 1,
                        style: text.bodyMedium?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ),
                  if (trailing != null)
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child: trailing,
                    ),
                  if (selected ?? false)
                    Padding(
                      padding: const EdgeInsets.only(left: 10),
                      child:
                          SFIcon(SF.check, size: 20, color: colors.primary),
                    ),
                  if (leadsOn)
                    Padding(
                      padding: const EdgeInsets.only(left: 8),
                      child: SFIcon(
                        SF.chevronRight,
                        size: 16,
                        color: colors.onSurfaceVariant.withValues(alpha: 0.5),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A title, a value and a track that fills from [origin] to the thumb.
///
/// The thumb moves with the finger from wherever it was put down, so it is
/// never hidden under it.
class PaneSlider extends StatefulWidget {
  const PaneSlider({
    super.key,
    required this.title,
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    required this.label,
    required this.onChanged,
    this.onChangeEnd,
    this.origin,
    this.rest,
  });

  final String title;
  final double value;
  final double min;
  final double max;
  final double step;
  final String Function(double value) label;
  final ValueChanged<double> onChanged;
  final VoidCallback? onChangeEnd;

  /// Where the filled part starts; at [min] when null.
  final double? origin;

  /// The value the thumb likes to stop at.
  final double? rest;

  @override
  State<PaneSlider> createState() => _PaneSliderState();
}

class _PaneSliderState extends State<PaneSlider> {
  static const _thumb = Size(38, 24);

  /// Where the finger has moved the thumb, before it is rounded to a step.
  double? _dragged;

  double _round(double value) =>
      ((value / widget.step).round() * widget.step)
          .clamp(widget.min, widget.max)
          .toDouble();

  void _set(double value) {
    var next = _round(value);
    final rest = widget.rest;
    if (rest != null &&
        (value - rest).abs() < (widget.max - widget.min) * 0.018) {
      next = rest;
    }
    if ((next - widget.value).abs() < widget.step / 2) return;
    if (next == rest) HapticFeedback.selectionClick();
    widget.onChanged(next);
  }

  void _end() {
    if (_dragged == null) return;
    setState(() => _dragged = null);
    widget.onChangeEnd?.call();
  }

  void _stepBy(int steps) {
    // Each swipe of VoiceOver moves a twentieth of the way.
    final size = math.max(widget.step, (widget.max - widget.min) / 20);
    widget.onChanged(_round(widget.value + steps * size));
    widget.onChangeEnd?.call();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final style = theme.textTheme.bodyLarge;
    final span = widget.max - widget.min;
    String labelOf(double value) => widget.label(_round(value));
    return Semantics(
      slider: true,
      label: widget.title,
      value: labelOf(widget.value),
      increasedValue: labelOf(widget.value + span / 20),
      decreasedValue: labelOf(widget.value - span / 20),
      onIncrease: () => _stepBy(1),
      onDecrease: () => _stepBy(-1),
      excludeSemantics: true,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final travel = constraints.maxWidth - 2 * 18 - _thumb.width;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (_) =>
                setState(() => _dragged = widget.value),
            onHorizontalDragUpdate: (details) {
              final from = _dragged;
              if (from == null || travel <= 0) return;
              _dragged = (from + details.delta.dx / travel * span)
                  .clamp(widget.min, widget.max)
                  .toDouble();
              _set(_dragged!);
            },
            onHorizontalDragEnd: (_) => _end(),
            onHorizontalDragCancel: _end,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(18, 9, 18, 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          widget.title,
                          style: style?.copyWith(color: colors.onSurface),
                        ),
                      ),
                      Text(
                        widget.label(widget.value),
                        style: style?.copyWith(
                          color: colors.onSurfaceVariant,
                          fontFeatures: const [FontFeature.tabularFigures()],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  TweenAnimationBuilder<double>(
                    tween: Tween(end: _dragged == null ? 1 : 1.14),
                    duration: const Duration(milliseconds: 160),
                    curve: Curves.easeOutCubic,
                    builder: (context, swell, _) => CustomPaint(
                      size: Size(double.infinity, _thumb.height),
                      painter: _SliderPainter(
                        at: (widget.value - widget.min) / span,
                        from:
                            ((widget.origin ?? widget.min) - widget.min) / span,
                        thumb: _thumb,
                        swell: swell,
                        fill: colors.primary,
                        track: colors.onSurface.withValues(alpha: 0.2),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _SliderPainter extends CustomPainter {
  const _SliderPainter({
    required this.at,
    required this.from,
    required this.thumb,
    required this.swell,
    required this.fill,
    required this.track,
  });

  final double at;
  final double from;
  final Size thumb;
  final double swell;
  final Color fill;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final middle = size.height / 2;
    final x = thumb.width / 2 + (size.width - thumb.width) * at;
    // The ends of the track are where the thumb can't go.
    final start = from <= 0 ? 0.0 : size.width * from;
    void bar(double left, double right, Color color) => canvas.drawRRect(
          RRect.fromLTRBR(left, middle - 3, right, middle + 3,
              const Radius.circular(3)),
          Paint()..color = color,
        );
    bar(0, size.width, track);
    bar(math.min(start, x), math.max(start, x), fill);
    final knob = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(x, middle),
        width: thumb.width * swell,
        height: thumb.height * swell,
      ),
      Radius.circular(thumb.height * swell / 2),
    );
    canvas
      ..drawRRect(
        knob.shift(const Offset(0, 1)),
        Paint()
          ..color = const Color(0x40000000)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawRRect(knob, Paint()..color = Colors.white);
  }

  @override
  bool shouldRepaint(_SliderPainter old) =>
      old.at != at ||
      old.from != from ||
      old.swell != swell ||
      old.fill != fill ||
      old.track != track;
}
