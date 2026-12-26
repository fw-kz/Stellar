import 'package:flutter/material.dart';

/// Melts the bottom of the artwork into the page.
class ArtworkFade extends StatelessWidget {
  const ArtworkFade({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (bounds) => const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xE6FFFFFF),
            Colors.white,
            Colors.white,
            Color(0xB8FFFFFF),
            Color(0x4DFFFFFF),
            Color(0x00FFFFFF),
          ],
          stops: [0, 0.14, 0.42, 0.6, 0.78, 0.9],
        ).createShader(bounds),
        child: child,
      );
}
