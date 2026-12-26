import 'package:flutter/material.dart';

/// Fullscreen fills the available window; rotation belongs to the OS.
class VideoPageLayout extends StatelessWidget {
  const VideoPageLayout({
    super.key,
    required this.fullscreen,
    required this.playerBuilder,
    required this.tabs,
    required this.pane,
  });

  final bool fullscreen;
  final Widget Function(bool fillsWindow) playerBuilder;
  final Widget tabs;

  /// Lies over a player that fills the window.
  final Widget pane;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, constraints) {
      final fillsWindow =
          fullscreen || constraints.maxWidth > constraints.maxHeight;
      return SafeArea(
        top: !fillsWindow,
        bottom: !fillsWindow,
        left: !fillsWindow,
        right: !fillsWindow,
        child: Stack(
          children: [
            Column(
              children: [
                Flexible(
                  flex: fillsWindow ? 1 : 0,
                  child: SizedBox(
                    height: fillsWindow ? double.infinity : null,
                    width: double.infinity,
                    child: AspectRatio(
                      aspectRatio: 16 / 9,
                      child: playerBuilder(fillsWindow),
                    ),
                  ),
                ),
                if (!fillsWindow) Expanded(child: tabs),
              ],
            ),
            if (fillsWindow) Positioned.fill(child: pane),
          ],
        ),
      );
    });
  }
}
