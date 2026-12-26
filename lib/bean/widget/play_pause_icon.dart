import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class PlayPauseIcon extends StatelessWidget {
  final bool playing;
  final double iconSize;
  final Color? iconColor;

  const PlayPauseIcon(
      {super.key, required this.playing, this.iconSize = 25, this.iconColor});

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 180),
        transitionBuilder: (child, animation) => ScaleTransition(
          scale: Tween(begin: 0.7, end: 1.0).animate(animation),
          child: FadeTransition(opacity: animation, child: child),
        ),
        child: SFIcon(
          playing ? SF.pause : SF.play,
          key: ValueKey(playing),
          size: iconSize,
          color: iconColor,
        ),
      );
}
