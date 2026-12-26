import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

const double _semanticStep = 0.05;

/// The time as Apple writes it: 6:21 or 1:39:25.
String clock(Duration time) {
  String pad(int n) => n.toString().padLeft(2, '0');
  final minutes = time.inMinutes % 60;
  final seconds = pad(time.inSeconds % 60);
  return time.inHours > 0
      ? '${time.inHours}:${pad(minutes)}:$seconds'
      : '$minutes:$seconds';
}

/// The timeline: the time that has passed, a white track that grows under the
/// finger, and the time that is left.
///
/// Every [onDragStart] is followed by exactly one [onDragEnd], also when the
/// bar is removed mid-drag.
class PlayerProgressBar extends StatefulWidget {
  const PlayerProgressBar({
    super.key,
    required this.progress,
    required this.buffered,
    required this.total,
    required this.onDragStart,
    required this.onDragUpdate,
    required this.onDragEnd,
    required this.onSeek,
    this.height = 38,
  });

  final Duration progress;
  final Duration buffered;
  final Duration total;
  final double height;
  final VoidCallback onDragStart;
  final ValueChanged<Duration> onDragUpdate;
  final void Function(bool cancelled) onDragEnd;

  /// Seeks from accessibility actions, outside of any drag.
  final ValueChanged<Duration> onSeek;

  @override
  State<PlayerProgressBar> createState() => _PlayerProgressBarState();
}

class _PlayerProgressBarState extends State<PlayerProgressBar> {
  /// Between the track and the times. The finger may land here too.
  static const _gap = 14.0;

  double? _dragFraction;

  bool get _seekable => widget.total > Duration.zero;

  double _fractionOf(Duration value) => _seekable
      ? (value.inMilliseconds / widget.total.inMilliseconds).clamp(0.0, 1.0)
      : 0;

  Duration _timeAt(double fraction) => Duration(
      milliseconds:
          (widget.total.inMilliseconds * fraction.clamp(0.0, 1.0)).round());

  @override
  void dispose() {
    // The recognizer goes away without reporting an end, and disposal runs
    // inside a frame, so the drag is closed right after it.
    if (_dragFraction != null) {
      final onDragEnd = widget.onDragEnd;
      scheduleMicrotask(() => onDragEnd(true));
    }
    super.dispose();
  }

  void _start(double fraction) {
    if (!_seekable) return;
    setState(() => _dragFraction = fraction);
    widget.onDragStart();
    widget.onDragUpdate(_timeAt(fraction));
  }

  void _move(double fraction) {
    if (_dragFraction == null) return;
    setState(() => _dragFraction = fraction);
    widget.onDragUpdate(_timeAt(fraction));
  }

  void _end({required bool cancelled}) {
    if (_dragFraction == null) return;
    setState(() => _dragFraction = null);
    widget.onDragEnd(cancelled || !_seekable);
  }

  static String _percent(double fraction) =>
      '${(fraction.clamp(0.0, 1.0) * 100).round()}%';

  @override
  Widget build(BuildContext context) {
    final style = Theme.of(context).textTheme.labelMedium!.copyWith(
      color: Colors.white,
      fontWeight: FontWeight.w600,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final dragged = _dragFraction;
    final current = dragged ?? _fractionOf(widget.progress);
    final position = dragged == null ? widget.progress : _timeAt(dragged);
    final left = widget.total > position ? widget.total - position : Duration.zero;
    return Semantics(
      slider: true,
      label: 'Playback position',
      value: _percent(current),
      increasedValue: _percent(current + _semanticStep),
      decreasedValue: _percent(current - _semanticStep),
      onIncrease: _seekable
          ? () => widget.onSeek(_timeAt(current + _semanticStep))
          : null,
      onDecrease: _seekable
          ? () => widget.onSeek(_timeAt(current - _semanticStep))
          : null,
      excludeSemantics: true,
      child: SizedBox(
        height: widget.height,
        child: Row(
          children: [
            const SizedBox(width: 18),
            _Time(
              clock(position),
              widest: clock(widget.total),
              style: style,
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) =>
                    _track(constraints.maxWidth, current),
              ),
            ),
            _Time(
              '-${clock(left)}',
              widest: '-${clock(widget.total)}',
              style: style.copyWith(color: const Color(0xB3FFFFFF)),
            ),
            const SizedBox(width: 18),
          ],
        ),
      ),
    );
  }

  Widget _track(double width, double current) {
    double fractionAt(Offset position) {
      final length = width - 2 * _gap;
      return length <= 0
          ? 0
          : ((position.dx - _gap) / length).clamp(0.0, 1.0);
    }

    return RawGestureDetector(
      behavior: HitTestBehavior.opaque,
      gestures: {
        _ProgressDragRecognizer:
            GestureRecognizerFactoryWithHandlers<_ProgressDragRecognizer>(
          _ProgressDragRecognizer.new,
          (recognizer) {
            recognizer.onStart =
                (details) => _start(fractionAt(details.localPosition));
            recognizer.onUpdate =
                (details) => _move(fractionAt(details.localPosition));
            recognizer.onEnd = (_) => _end(cancelled: recognizer.cancelled);
          },
        ),
      },
      child: SizedBox(
        height: widget.height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: _gap),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _dragFraction == null ? 7 : 12),
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 180),
            curve: Curves.easeOutCubic,
            builder: (context, thickness, _) => RepaintBoundary(
              child: CustomPaint(
                size: Size.infinite,
                painter: _TrackPainter(
                  current: current,
                  buffered: _fractionOf(widget.buffered),
                  thickness: thickness,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A time that keeps the room of the [widest] one, so that the track doesn't
/// move while the seconds go by.
class _Time extends StatelessWidget {
  const _Time(this.time, {required this.widest, required this.style});

  final String time;
  final String widest;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Stack(
        alignment: Alignment.center,
        children: [
          Text(
            widest,
            maxLines: 1,
            style: style.copyWith(color: Colors.transparent),
          ),
          Text(time, maxLines: 1, style: style),
        ],
      );
}

// Accepts on contact so a press seeks at once. A cancelled pointer still ends
// in onEnd, so the flag tells the two apart.
class _ProgressDragRecognizer extends HorizontalDragGestureRecognizer {
  bool cancelled = false;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    cancelled = false;
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerCancelEvent) cancelled = true;
    super.handleEvent(event);
  }

  @override
  String get debugDescription => 'progress drag';
}

class _TrackPainter extends CustomPainter {
  const _TrackPainter({
    required this.current,
    required this.buffered,
    required this.thickness,
  });

  final double current;
  final double buffered;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final track = Rect.fromCenter(
      center: size.center(Offset.zero),
      width: size.width,
      height: thickness,
    );
    canvas.clipRRect(
      RRect.fromRectAndRadius(track, Radius.circular(thickness / 2)),
    );
    void fill(double fraction, Color color) => canvas.drawRect(
          Rect.fromLTWH(
              track.left, track.top, track.width * fraction, track.height),
          Paint()..color = color,
        );
    fill(1, const Color(0x40FFFFFF));
    fill(buffered, const Color(0x4DFFFFFF));
    fill(current, Colors.white);
  }

  @override
  bool shouldRepaint(_TrackPainter old) =>
      old.current != current ||
      old.buffered != buffered ||
      old.thickness != thickness;
}
