import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/pages/player/player_progress_bar.dart';

/// The small piece of glass that answers a gesture: a swipe along the video,
/// the volume, the brightness, or a held finger.
class PlayerHud extends StatefulWidget {
  const PlayerHud({
    super.key,
    required this.child,
    this.disableAnimations = false,
  });

  /// What to tell, or null when there is nothing. The last one stays on the
  /// glass while it leaves.
  final Widget? child;
  final bool disableAnimations;

  @override
  State<PlayerHud> createState() => _PlayerHudState();
}

class _PlayerHudState extends State<PlayerHud>
    with SingleTickerProviderStateMixin {
  late final AnimationController _shown = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: widget.child == null ? 0 : 1,
  );
  late final Animation<double> _scale = CurvedAnimation(
    parent: _shown,
    curve: Curves.easeOutBack,
    reverseCurve: Curves.easeInCubic,
  );
  late Widget _content = widget.child ?? const SizedBox(width: 60);

  @override
  void didUpdateWidget(PlayerHud oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.child case final child?) _content = child;
    final target = widget.child == null ? 0.0 : 1.0;
    if (widget.disableAnimations) {
      _shown.value = target;
    } else if (target == 1) {
      _shown.forward();
    } else {
      _shown.reverse();
    }
  }

  @override
  void dispose() {
    _shown.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
        child: AnimatedBuilder(
          animation: _shown,
          // Glass can't fade, so it grows out of nothing.
          builder: (context, child) => Offstage(
            offstage: _shown.isDismissed,
            child: Transform.scale(
              scale: _scale.value.clamp(0.02, 2),
              child: child,
            ),
          ),
          child: Glass(
            style: GlassStyle.clear,
            child: SizedBox(
              height: 40,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: DefaultTextStyle.merge(
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    color: Colors.white,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                  maxLines: 1,
                  child: _content,
                ),
              ),
            ),
          ),
        ),
      );
}

class _Line extends StatelessWidget {
  const _Line({required this.icon, required this.children});

  final IconData icon;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SFIcon(icon, size: 21, color: Colors.white),
          const SizedBox(width: 9),
          ...children,
        ],
      );
}

/// How loud or how bright it is, from 0 to 1.
class HudLevel extends StatelessWidget {
  const HudLevel.volume(this.level, {super.key}) : _isVolume = true;
  const HudLevel.brightness(this.level, {super.key}) : _isVolume = false;

  final double level;
  final bool _isVolume;

  IconData get _icon {
    if (!_isVolume) return level < 0.3 ? SF.sunLow : SF.sunHigh;
    return level <= 0
        ? SF.volumeOff
        : level < 0.45
            ? SF.volumeLow
            : SF.volumeHigh;
  }

  @override
  Widget build(BuildContext context) => _Line(
        icon: _icon,
        children: [
          Semantics(
            label: _isVolume ? 'Volume' : 'Brightness',
            value: '${(level.clamp(0, 1) * 100).round()}%',
            child: SizedBox(
              width: 128,
              height: 7,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(4),
                child: ColoredBox(
                  color: const Color(0x40FFFFFF),
                  child: FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: level.clamp(0.0, 1.0),
                    child: const ColoredBox(color: Colors.white),
                  ),
                ),
              ),
            ),
          ),
        ],
      );
}

/// Where a swipe along the video leads.
class HudSeek extends StatelessWidget {
  const HudSeek({
    super.key,
    required this.from,
    required this.to,
    required this.total,
    required this.direction,
    required this.cancelling,
  });

  final Duration from;
  final Duration to;
  final Duration total;

  /// Which way the finger moves, for as long as nothing has changed yet.
  final int direction;
  final bool cancelling;

  @override
  Widget build(BuildContext context) {
    final forward = to == from ? direction >= 0 : to > from;
    return _Line(
      icon: cancelling
          ? SF.close
          : forward
              ? SF.forward
              : SF.rewind,
      children: [
        if (cancelling)
          const Text('Let go to cancel')
        else ...[
          Text('${forward ? '+' : '-'}${clock((to - from).abs())}'),
          const SizedBox(width: 10),
          Text(
            '${clock(to)} / ${clock(total)}',
            style: const TextStyle(color: Color(0xB3FFFFFF)),
          ),
        ],
      ],
    );
  }
}

/// The speed while a finger is held on the video.
class HudSpeed extends StatelessWidget {
  const HudSpeed(this.speed, {super.key});

  final double speed;

  @override
  Widget build(BuildContext context) =>
      _Line(icon: SF.speed, children: [Text(speedLabel(speed))]);
}

/// A speed as people write it, such as 1.25× or 2×.
String speedLabel(double speed) {
  final text = speed
      .toStringAsFixed(2)
      .replaceFirst(RegExp(r'\.?0+$'), '');
  return '$text×';
}
