import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:media_kit_video/media_kit_video.dart';
import 'package:kazumi/bean/widget/coloured.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:kazumi/utils/theme.dart';

class PlayerItemSurface extends StatefulWidget {
  const PlayerItemSurface({
    super.key,
    required this.playerController,
  });

  final PlayerController playerController;

  @override
  State<PlayerItemSurface> createState() => _PlayerItemSurfaceState();
}

class _PlayerItemSurfaceState extends State<PlayerItemSurface> {
  static final _subtitles = SubtitleViewConfiguration(
    style: TextStyle(
      fontFamily: AppleFont.display,
      color: Colors.pink,
      fontSize: 48.0,
      background: Paint()..color = Colors.transparent,
      decoration: TextDecoration.none,
      fontWeight: FontWeight.bold,
      shadows: const [
        Shadow(
          offset: Offset(1.0, 1.0),
          blurRadius: 3.0,
          color: Color.fromARGB(255, 255, 255, 255),
        ),
        Shadow(
          offset: Offset(-1.0, -1.0),
          blurRadius: 3.0,
          color: Color.fromARGB(125, 255, 255, 255),
        ),
      ],
    ),
    textAlign: TextAlign.center,
    padding: const EdgeInsets.all(24.0),
  );

  @override
  Widget build(BuildContext context) {
    final playerController = widget.playerController;
    return Observer(builder: (context) {
      if (playerController.playback.loading ||
          playerController.playback.videoController == null) {
        return Container(
          color: Colors.black,
          child: const Center(
            child: CircularProgressIndicator(),
          ),
        );
      }

      final aspectRatioMode = playerController.panel.aspectRatioMode;
      final look = playerController.panel.colour;
      final video = LayoutBuilder(builder: (context, box) {
        playerController.playback.showVideoIn(
          box.biggest * MediaQuery.devicePixelRatioOf(context),
          aspectRatioMode.fit,
        );
        final controller = playerController.playback.videoController!;
        return ValueListenableBuilder(
          valueListenable: controller.rect,
          builder: (context, frame, _) => Video(
            controller: controller,
            controls: NoVideoControls,
            pauseUponEnteringBackgroundMode: false,
            // Black only hides the empty picture before the first frame. The
            // player behind it is black already, whatever the colours are.
            fill: frame == null || frame.width <= 1
                ? Colors.black
                : Colors.transparent,
            fit: aspectRatioMode.fit,
            subtitleViewConfiguration: _subtitles,
          ),
        );
      });

      final frameAspectRatio = aspectRatioMode.frameAspectRatio;
      return Coloured(
        look: look,
        child: frameAspectRatio == null
            ? video
            : AspectRatio(aspectRatio: frameAspectRatio, child: video),
      );
    });
  }
}
