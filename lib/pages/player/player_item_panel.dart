import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/collect_button.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/glass_menu_button.dart';
import 'package:kazumi/bean/widget/play_pause_icon.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/pages/player/controller/player_aspect_ratio.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:kazumi/pages/player/player_glass.dart';
import 'package:kazumi/pages/player/player_hud.dart';
import 'package:kazumi/pages/player/player_panel_hold.dart';
import 'package:kazumi/pages/player/player_progress_bar.dart';
import 'package:kazumi/pages/player/syncplay_chat.dart';
import 'package:kazumi/pages/video/video_controller.dart';

/// The controls on the picture, all of them clear glass.
class PlayerItemPanel extends StatefulWidget {
  const PlayerItemPanel({
    super.key,
    required this.playerController,
    required this.videoPageController,
    required this.fillsWindow,
    required this.onBackPressed,
    required this.openPane,
    required this.handleFullscreen,
    required this.handleScreenShot,
    required this.onNextEpisode,
    required this.handleProgressBarDragStart,
    required this.handleProgressBarDragEnd,
    required this.panelVisibilityController,
    required this.keyboardFocus,
    required this.acquirePlayerPanelHold,
    required this.onMenuVisibilityChanged,
    required this.skipOP,
    this.disableAnimations = false,
  });

  final PlayerController playerController;
  final VideoPageController videoPageController;
  final bool fillsWindow;
  final VoidCallback onBackPressed;
  final ValueChanged<PlayerPane> openPane;
  final VoidCallback handleFullscreen;
  final VoidCallback handleScreenShot;
  final VoidCallback handleProgressBarDragStart;
  final void Function(bool cancelled) handleProgressBarDragEnd;
  final AnimationController panelVisibilityController;
  final FocusNode keyboardFocus;
  final PlayerPanelHold Function() acquirePlayerPanelHold;
  final ValueChanged<bool> onMenuVisibilityChanged;
  final VoidCallback onNextEpisode;
  final VoidCallback skipOP;
  final bool disableAnimations;

  @override
  State<PlayerItemPanel> createState() => _PlayerItemPanelState();
}

class _PlayerItemPanelState extends State<PlayerItemPanel> {
  static const _edge = 12.0;
  static const _shade = [Shadow(color: Color(0x99000000), blurRadius: 10)];

  late final PlayerController playerController = widget.playerController;
  late final VideoPageController videoPageController =
      widget.videoPageController;
  late final Animation<double> _visibility = CurvedAnimation(
    parent: widget.panelVisibilityController,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  PlayerPanelHold? _menuHold;

  @override
  void dispose() {
    _menuClosed();
    super.dispose();
  }

  /// The controls stay for as long as a menu is open.
  void _menuOpened() {
    if (_menuHold != null) return;
    widget.onMenuVisibilityChanged(true);
    _menuHold = widget.acquirePlayerPanelHold();
  }

  void _menuClosed() {
    final hold = _menuHold;
    if (hold == null) return;
    _menuHold = null;
    widget.onMenuVisibilityChanged(false);
    hold.release();
  }

  void _showForwardChange() {
    KazumiDialog.show(
      builder: (context) {
        var input = '';
        return AlertDialog(
          title: const Text('Skip length (seconds)'),
          content: TextField(
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              floatingLabelBehavior: FloatingLabelBehavior.never,
              labelText: playerController.playback.buttonSkipTime.toString(),
            ),
            onChanged: (value) {
              input = value;
            },
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => KazumiDialog.dismiss(),
              child: Text(
                'Cancel',
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
              ),
            ),
            TextButton(
              onPressed: () {
                if (input.isNotEmpty) {
                  playerController.setButtonForwardTime(int.parse(input));
                }
                KazumiDialog.dismiss();
              },
              child: const Text('OK'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, constraints) => _build(
          constraints.maxWidth < MediaQuery.textScalerOf(context).scale(600),
        ),
      );

  Widget _build(bool compact) {
    // Upright, the page around the video already keeps clear of the edges.
    final beside = !compact && widget.fillsWindow;
    final home = beside ? MediaQuery.paddingOf(context).bottom : 0.0;
    Widget inset(Widget child) => SafeArea(
          top: false,
          bottom: false,
          left: beside,
          right: beside,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _edge),
            child: child,
          ),
        );
    return Observer(
      builder: (context) {
        final locked = playerController.panel.lockPanel;
        return Stack(
          alignment: Alignment.center,
          children: [
            if (!locked) ...[
              _scrim(top: true, height: compact ? 60 : 90),
              _scrim(top: false, height: compact ? 80 : 170),
              Positioned.fill(
                child: _Grown(
                  shown: _visibility,
                  child: _centre(compact),
                ),
              ),
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: _Slid(
                  shown: _visibility,
                  from: 1,
                  child: Padding(
                    padding: EdgeInsets.only(
                        bottom: compact ? 8 : home.clamp(14, 40)),
                    child: inset(_bottomBar(compact)),
                  ),
                ),
              ),
            ],
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: _Slid(
                shown: _visibility,
                from: -1,
                child: Padding(
                  padding: EdgeInsets.only(top: compact ? 8 : 14),
                  child: inset(locked ? _unlockButton() : _topBar(compact)),
                ),
              ),
            ),
            _hud(compact),
          ],
        );
      },
    );
  }

  Widget _scrim({required bool top, required double height}) => Positioned(
        top: top ? 0 : null,
        bottom: top ? null : 0,
        left: 0,
        right: 0,
        height: height,
        child: IgnorePointer(
          child: FadeTransition(
            opacity: _visibility,
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: top ? Alignment.topCenter : Alignment.bottomCenter,
                  end: top ? Alignment.bottomCenter : Alignment.topCenter,
                  colors: [
                    top ? const Color(0x66000000) : const Color(0x99000000),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Widget _hud(bool compact) => Observer(
        builder: (context) {
          final panel = playerController.panel;
          final playback = playerController.playback;
          // Only what is on the glass may follow the seconds.
          final child = panel.showSeekTime
              ? HudSeek(
                  from: playback.playerPosition,
                  to: playback.currentPosition,
                  total: playback.duration,
                  direction: panel.seekDirection,
                  cancelling: panel.seekCancelPending,
                )
              : panel.showPlaySpeed
                  ? HudSpeed(playback.playerSpeed)
                  : panel.showVolume
                      ? HudLevel.volume(playback.volume / 100)
                      : panel.showBrightness
                          ? HudLevel.brightness(panel.brightness)
                          : null;
          return Positioned(
            // Clear of the buttons in the corners of a small player.
            top: compact && panel.showVideoController ? 52 : 17,
            child: PlayerHud(
              disableAnimations: widget.disableAnimations,
              child: child,
            ),
          );
        },
      );

  /// Back, play and forward.
  Widget _centre(bool compact) {
    final play = compact ? 62.0 : 88.0;
    final skip = compact ? 46.0 : 62.0;
    final gap = SizedBox(width: compact ? 28 : 52);
    void skipBy(int seconds) {
      HapticFeedback.lightImpact();
      playerController.seekBy(Duration(seconds: seconds));
    }

    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        PlayerGlassCircle(
          label: 'Back 10 seconds',
          size: skip,
          onPressed: () => skipBy(-10),
          child: SFIcon(SF.back10, color: Colors.white, size: skip * 0.54),
        ),
        gap,
        Observer(
          builder: (context) {
            final playback = playerController.playback;
            final playing = playback.playing;
            return PlayerGlassCircle(
              label: playing ? 'Pause' : 'Play',
              size: play,
              onPressed: () {
                HapticFeedback.lightImpact();
                playerController.playOrPause();
              },
              child: playback.isBuffering || videoPageController.loading
                  ? SizedBox.square(
                      dimension: play * 0.4,
                      child: const CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 3,
                      ),
                    )
                  : PlayPauseIcon(
                      iconColor: Colors.white,
                      iconSize: play * 0.52,
                      playing: playing,
                    ),
            );
          },
        ),
        gap,
        PlayerGlassCircle(
          label: 'Forward 10 seconds',
          size: skip,
          onPressed: () => skipBy(10),
          child: SFIcon(SF.forward10, color: Colors.white, size: skip * 0.54),
        ),
      ],
    );
  }

  Widget _action(
    IconData icon,
    String label,
    VoidCallback? onPressed, {
    double width = 46,
  }) =>
      PlayerGlassAction(
        label: label,
        width: width,
        onPressed: onPressed,
        child: SFIcon(icon, size: 22, color: Colors.white),
      );

  Widget _topBar(bool compact) {
    final size = compact ? 40.0 : 46.0;
    final width = compact ? 42.0 : 46.0;
    final seconds = playerController.playback.buttonSkipTime;
    return Row(
      children: [
        PlayerGlassCircle(
          label: 'Back',
          size: size,
          onPressed: widget.onBackPressed,
          child: const SFIcon(SF.back, color: Colors.white, size: 22),
        ),
        if (!compact) ...[
          const SizedBox(width: 10),
          PlayerGlassCapsule(
            height: size,
            children: [
              _action(SF.camera, 'Screenshot', widget.handleScreenShot),
              _action(
                SF.unlock,
                'Lock controls',
                () => playerController.panel.lockPanel = true,
              ),
            ],
          ),
        ],
        const Spacer(),
        PlayerGlassCapsule(
          height: size,
          children: [
            PlayerGlassAction(
              label: 'Skip $seconds seconds. Hold to change',
              width: width,
              onPressed: widget.skipOP,
              onLongPress: _showForwardChange,
              child: Image.asset(
                'assets/images/forward_80.png',
                color: Colors.white,
                height: 24,
              ),
            ),
            CollectButton.custom(
              bangumiItem: videoPageController.bangumiItem,
              onOpen: _menuOpened,
              onClose: _menuClosed,
              builder: (context, type, toggle) => _action(
                type.icon,
                'Library: ${type.label}',
                toggle,
                width: width,
              ),
            ),
            _action(
              SF.more,
              'More options',
              () => widget.openPane(PlayerPane.options),
              width: width,
            ),
          ],
        ),
      ],
    );
  }

  /// Exactly where the lock was, so that the same tap undoes it.
  Widget _unlockButton() => Row(
        children: [
          const SizedBox(width: 46 + 10 + 4 + 46),
          PlayerGlassCircle(
            label: 'Unlock controls',
            size: 46,
            onPressed: () => playerController.panel.lockPanel = false,
            child: const SFIcon(SF.lock, color: Colors.white, size: 22),
          ),
        ],
      );

  Widget _bottomBar(bool compact) {
    final timeline = Glass(
      style: GlassStyle.clear,
      // The seconds only redraw the timeline.
      child: Observer(
        builder: (context) => PlayerProgressBar(
          height: compact ? 34 : 38,
          progress: playerController.playback.currentPosition,
          buffered: playerController.playback.buffer,
          total: playerController.playback.duration,
          onDragStart: widget.handleProgressBarDragStart,
          onDragUpdate: (position) =>
              playerController.seeking.updateInteractiveSeek(position),
          onDragEnd: widget.handleProgressBarDragEnd,
          onSeek: playerController.seek,
        ),
      ),
    );
    if (compact) {
      return Row(
        children: [
          Expanded(child: timeline),
          const SizedBox(width: 8),
          PlayerGlassCircle(
            label: videoPageController.isFullscreen
                ? 'Exit full screen'
                : 'Full screen',
            size: 34,
            onPressed: widget.handleFullscreen,
            child: SFIcon(
              videoPageController.isFullscreen
                  ? SF.fullscreenExit
                  : SF.fullscreen,
              color: Colors.white,
              size: 18,
            ),
          ),
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Observer(
                builder: (context) =>
                    playerController.syncplay.syncplayRoom.isEmpty
                        ? _title()
                        : _roomChat(),
              ),
            ),
            const SizedBox(width: 16),
            PlayerGlassCapsule(
              height: 46,
              children: [
                _action(
                  SF.sparkles,
                  'Upscaling',
                  () => widget.openPane(PlayerPane.upscaling),
                ),
                Observer(builder: (context) => _speedButton()),
                GlassMenu(
                  onOpen: _menuOpened,
                  onClose: _menuClosed,
                  entries: aspectRatioEntries(playerController),
                  builder: (context, toggle) =>
                      _action(SF.aspect, 'Aspect ratio', toggle),
                ),
              ],
            ),
            const SizedBox(width: 10),
            PlayerGlassCapsule(
              height: 46,
              children: [
                _action(
                  SF.playlist,
                  'Episodes',
                  () => widget.openPane(PlayerPane.episodes),
                ),
                _action(SF.next, 'Next episode', widget.onNextEpisode),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        timeline,
      ],
    );
  }

  Widget _speedButton() {
    final speed = playerController.playback.playerSpeed;
    void open() => widget.openPane(PlayerPane.speed);
    if (speed == 1) return _action(SF.speed, 'Speed', open);
    return PlayerGlassAction(
      label: 'Speed, ${speedLabel(speed)}',
      width: 56,
      onPressed: open,
      child: Text(
        speedLabel(speed),
        style: Theme.of(context)
            .textTheme
            .titleMedium
            ?.copyWith(color: Colors.white),
      ),
    );
  }

  Widget _title() {
    final text = Theme.of(context).textTheme;
    final selected = videoPageController.selectedEpisode;
    final episode =
        videoPageController.resolveEpisode(selected)?.displayTitle ?? '';
    return Padding(
      padding: const EdgeInsets.only(left: 6, bottom: 1),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (episode.isNotEmpty)
            Text(
              episode,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: text.titleSmall
                  ?.copyWith(color: const Color(0xB3FFFFFF), shadows: _shade),
            ),
          Text(
            videoPageController.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style:
                text.headlineSmall?.copyWith(color: Colors.white, shadows: _shade),
          ),
        ],
      ),
    );
  }

  /// Takes the place of the title in a Watch Together room.
  Widget _roomChat() => Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 360),
          child: PlayerPanelHoldFocusRegion(
            acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
            child: SyncPlayChatField(
              onVideo: true,
              onSend: playerController.sendSyncPlayChatMessage,
              onDone: widget.keyboardFocus.requestFocus,
            ),
          ),
        ),
      );
}

/// The ways a video can fill the screen, for a menu.
List<GlassMenuEntry> aspectRatioEntries(PlayerController playerController) => [
      for (final ratio in PlayerAspectRatio.values)
        GlassMenuEntry(
          label: ratio.label,
          symbol: ratio.symbol,
          selected: ratio == playerController.panel.aspectRatioMode,
          onPressed: () => playerController.panel.aspectRatioMode = ratio,
        ),
    ];

/// Slides a bar in from outside the picture. Glass can't fade, and a bar that
/// is away leaves nothing for the phone to draw.
class _Slid extends StatelessWidget {
  const _Slid({required this.shown, required this.from, required this.child});

  final Animation<double> shown;

  /// How many of its own heights away the bar starts.
  final double from;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: shown,
        builder: (context, child) => Offstage(
          offstage: shown.isDismissed,
          child: FractionalTranslation(
            translation: Offset(0, from * (1 - shown.value)),
            child: child,
          ),
        ),
        child: child,
      );
}

/// Lets the buttons in the middle grow out of nothing.
class _Grown extends StatelessWidget {
  const _Grown({required this.shown, required this.child});

  final Animation<double> shown;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: shown,
        builder: (context, child) => Offstage(
          offstage: shown.value <= 0.02,
          child: Transform.scale(
            scale: shown.value.clamp(0.02, 1),
            child: child,
          ),
        ),
        child: child,
      );
}
