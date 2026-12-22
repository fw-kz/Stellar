import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/bean/widget/play_pause_icon.dart';
import 'package:kazumi/pages/player/player_adjustment_hud.dart';
import 'package:kazumi/pages/player/controller/player_aspect_ratio.dart';
import 'package:kazumi/pages/player/player_panel_hold.dart';
import 'package:kazumi/pages/video/video_controller.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/services/player/remote.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/services/player/timed_shutdown_service.dart';
import 'package:kazumi/utils/format.dart';
import 'package:kazumi/pages/player/player_transport_bar.dart';
import 'package:kazumi/pages/player/player_progress_bar.dart';
import 'package:kazumi/pages/player/syncplay_chat.dart';

class PlayerItemPanel extends StatefulWidget {
  const PlayerItemPanel({
    super.key,
    required this.playerController,
    required this.videoPageController,
    required this.fillsWindow,
    required this.onBackPressed,
    required this.setPlaybackSpeed,
    required this.handleFullscreen,
    required this.handleScreenShot,
    required this.onNextEpisode,
    required this.handleProgressBarDragStart,
    required this.handleProgressBarDragEnd,
    required this.showSuperResolutionDialog,
    required this.panelVisibilityController,
    this.onToggleSidePanel,
    required this.keyboardFocus,
    required this.acquirePlayerPanelHold,
    required this.onMenuVisibilityChanged,
    required this.skipOP,
    required this.showVideoInfo,
    required this.showSyncPlayPanel,
    required this.pauseForTimedShutdown,
    this.disableAnimations = false,
  });

  final PlayerController playerController;
  final VideoPageController videoPageController;
  final bool fillsWindow;
  final VoidCallback onBackPressed;
  final Future<void> Function(double) setPlaybackSpeed;
  final VoidCallback? onToggleSidePanel;
  final VoidCallback handleFullscreen;
  final VoidCallback handleScreenShot;
  final VoidCallback handleProgressBarDragStart;
  final void Function(bool cancelled) handleProgressBarDragEnd;
  final VoidCallback showSuperResolutionDialog;
  final AnimationController panelVisibilityController;
  final FocusNode keyboardFocus;
  final PlayerPanelHold Function() acquirePlayerPanelHold;
  final ValueChanged<bool> onMenuVisibilityChanged;
  final VoidCallback onNextEpisode;
  final VoidCallback skipOP;
  final VoidCallback showVideoInfo;
  final VoidCallback showSyncPlayPanel;
  final VoidCallback pauseForTimedShutdown;
  final bool disableAnimations;

  @override
  State<PlayerItemPanel> createState() => _PlayerItemPanelState();
}

class _PlayerItemPanelState extends State<PlayerItemPanel> {
  late final Animation<Offset> _topOffsetAnimation;
  late final Animation<Offset> _bottomOffsetAnimation;
  late final Animation<Offset> _rightOffsetAnimation;
  late final VideoPageController videoPageController =
      widget.videoPageController;
  late final PlayerController playerController;

  void _showForwardChange() {
    KazumiDialog.show(
      builder: (context) {
        var input = '';
        return AlertDialog(
          title: const Text('Skip length (seconds)'),
          content: TextField(
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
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
  void initState() {
    super.initState();
    playerController = widget.playerController;
    final visibility = widget.panelVisibilityController.drive(
      CurveTween(curve: Curves.easeInOut),
    );
    _topOffsetAnimation = visibility.drive(
      Tween<Offset>(begin: const Offset(0, -1), end: Offset.zero),
    );
    _bottomOffsetAnimation = visibility.drive(
      Tween<Offset>(begin: const Offset(0, 1), end: Offset.zero),
    );
    _rightOffsetAnimation = visibility.drive(
      Tween<Offset>(begin: const Offset(1, 0), end: Offset.zero),
    );
  }

  Widget _forwardButton() {
    return Tooltip(
      message:
          'Skip ${playerController.playback.buttonSkipTime} seconds. Hold to change',
      child: GestureDetector(
        onLongPress: _showForwardChange,
        child: IconButton(
          icon: Image.asset(
            'assets/images/forward_80.png',
            color: Colors.white,
            height: 24,
          ),
          onPressed: widget.skipOP,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _buildPanel(
      constraints.maxWidth < MediaQuery.textScalerOf(context).scale(600),
    ),
  );

  Widget _buildPanel(bool compact) {
    return Stack(
      alignment: Alignment.center,
      children: [
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: _buildScrim(
            height: 50,
            colors: const [Colors.black45, Colors.transparent],
            offset: _topOffsetAnimation,
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: _buildScrim(
            height: 100,
            colors: const [Colors.transparent, Colors.black45],
            offset: _bottomOffsetAnimation,
          ),
        ),
        Positioned(
          top: 25,
          child: Observer(
            builder: (context) {
              // Hidden HUDs must not observe playback ticks.
              final visible = playerController.panel.showSeekTime;
              return PlayerSeekHud(
                visible: visible,
                currentPosition: visible
                    ? playerController.playback.currentPosition
                    : Duration.zero,
                playerPosition: visible
                    ? playerController.playback.playerPosition
                    : Duration.zero,
                duration: visible
                    ? playerController.playback.duration
                    : Duration.zero,
                direction: playerController.panel.seekDirection,
                cancelPending: playerController.panel.seekCancelPending,
                disableAnimations: widget.disableAnimations,
              );
            },
          ),
        ),
        Positioned(
          top: 25,
          child: Observer(
            builder: (context) {
              return PlayerSpeedHud(
                visible: playerController.panel.showPlaySpeed,
                speed: playerController.playback.playerSpeed,
                disableAnimations: widget.disableAnimations,
              );
            },
          ),
        ),
        Positioned(
          top: 25,
          child: Observer(
            builder: (context) {
              final showVolume = playerController.panel.showVolume;
              final showBrightness = playerController.panel.showBrightness;
              return PlayerAdjustmentHud(
                visible: showVolume || showBrightness,
                type: showVolume
                    ? PlayerAdjustmentHudType.volume
                    : PlayerAdjustmentHudType.brightness,
                value: showVolume
                    ? playerController.playback.volume
                    : playerController.panel.brightness,
                disableAnimations: widget.disableAnimations,
              );
            },
          ),
        ),
        Positioned(
          right: 0,
          top: 0,
          bottom: 0,
          child: Observer(
            builder: (context) {
              if ((compact || !widget.fillsWindow) &&
                  !playerController.panel.lockPanel) {
                return const SizedBox.shrink();
              }
              return Visibility(
                visible: widget.disableAnimations
                    ? playerController.panel.showVideoController
                    : true,
                child: widget.disableAnimations
                    ? _rightControls
                    : SlideTransition(
                        position: _rightOffsetAnimation,
                        child: _rightControls,
                      ),
              );
            },
          ),
        ),
        Positioned.fill(child: _buildCentreControls(compact)),
        Positioned(
          top: 0,
          left: 0,
          right: 0,
          child: Observer(
            builder: (context) {
              return Visibility(
                visible:
                    !playerController.panel.lockPanel &&
                    (widget.disableAnimations
                        ? playerController.panel.showVideoController
                        : true),
                child: widget.disableAnimations
                    ? _buildTopControls(compact)
                    : SlideTransition(
                        position: _topOffsetAnimation,
                        child: _buildTopControls(compact),
                      ),
              );
            },
          ),
        ),
        Positioned(
          bottom: 0,
          left: 0,
          right: 0,
          child: Observer(
            builder: (context) {
              return Visibility(
                visible:
                    !playerController.panel.lockPanel &&
                    (widget.disableAnimations
                        ? playerController.panel.showVideoController
                        : true),
                child: widget.disableAnimations
                    ? _buildBottomControls(compact)
                    : SlideTransition(
                        position: _bottomOffsetAnimation,
                        child: _buildBottomControls(compact),
                      ),
              );
            },
          ),
        ),
      ],
    );
  }

  Widget _buildScrim({
    required double height,
    required List<Color> colors,
    required Animation<Offset> offset,
  }) => Observer(
    builder: (context) {
      final scrim = Container(
        height: height,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: colors,
          ),
        ),
      );
      return Visibility(
        visible:
            !playerController.panel.lockPanel &&
            (!widget.disableAnimations ||
                playerController.panel.showVideoController),
        child: widget.disableAnimations
            ? scrim
            : SlideTransition(position: offset, child: scrim),
      );
    },
  );

  List<Widget> _choiceItems<T>(
    Iterable<T> values, {
    required String Function(T) label,
    required bool Function(T) selected,
    required void Function(T) onSelected,
  }) => [
    for (final value in values)
      KazumiMenuItem(
        onPressed: () => onSelected(value),
        label: label(value),
        selected: selected(value),
      ),
  ];

  List<Widget> get _aspectRatioItems => _choiceItems(
    PlayerAspectRatio.values,
    label: (value) => value.label,
    selected: (value) => value == playerController.panel.aspectRatioMode,
    onSelected: (value) => playerController.panel.aspectRatioMode = value,
  );

  List<Widget> get _speedItems => _choiceItems(
    defaultPlaySpeedList,
    label: (value) => '${value}x',
    selected: (value) => value == playerController.playback.playerSpeed,
    onSelected: widget.setPlaybackSpeed,
  );

  Widget _menuButton({
    required Widget child,
    required List<Widget> items,
    String? tooltip,
  }) => PlayerPanelHoldMenuAnchor(
    acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
    onVisibilityChanged: widget.onMenuVisibilityChanged,
    builder: (context, toggle) => tooltip == null
        ? TextButton(onPressed: toggle, child: child)
        : IconButton(onPressed: toggle, icon: child, tooltip: tooltip),
    menuChildren: items,
  );

  Widget get _syncPlayMenuItem => KazumiMenuItem(
    onPressed: widget.showSyncPlayPanel,
    label: 'Watch Together',
  );

  /// Only there in a Watch Together room.
  Widget get _roomChat => Observer(
    builder: (context) {
      if (playerController.syncplay.syncplayRoom.isEmpty) {
        return const SizedBox.shrink();
      }
      return Align(
        alignment: Alignment.centerLeft,
        child: Container(
          constraints: const BoxConstraints(maxWidth: 360),
          padding: const EdgeInsets.symmetric(horizontal: 8),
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
    },
  );

  Widget get _wideControls => Row(
    children: [
      Expanded(child: _roomChat),
      TextButton(
        onPressed: widget.showSuperResolutionDialog,
        child: const Text('Upscaling', style: TextStyle(color: Colors.white)),
      ),
      _menuButton(
        child: Text(
          playerController.playback.playerSpeed == 1
              ? 'Speed'
              : '${playerController.playback.playerSpeed}x',
          style: const TextStyle(color: Colors.white),
        ),
        items: _speedItems,
      ),
      _menuButton(
        child: const Icon(Icons.aspect_ratio_rounded, color: Colors.white),
        tooltip: 'Aspect ratio',
        items: _aspectRatioItems,
      ),
      if (widget.onToggleSidePanel != null)
        IconButton(
          color: Colors.white,
          icon: const Icon(Icons.menu_open_rounded),
          tooltip: 'Episodes',
          onPressed: widget.onToggleSidePanel,
        ),
    ],
  );

  /// Back, play and forward as clear glass over the picture.
  Widget _buildCentreControls(bool compact) {
    final play = compact ? 64.0 : 88.0;
    final skip = compact ? 48.0 : 62.0;
    void skipBy(int seconds) {
      HapticFeedback.lightImpact();
      playerController.seekBy(Duration(seconds: seconds));
    }

    Widget button(
      String label,
      double size,
      Widget child,
      VoidCallback onTap,
    ) => GlassPress(
      label: label,
      onPressed: onTap,
      child: Glass(
        style: GlassStyle.clear,
        child: SizedBox.square(
          dimension: size,
          child: Center(child: child),
        ),
      ),
    );

    return AnimatedBuilder(
      animation: widget.panelVisibilityController,
      builder: (context, child) {
        // Glass can't fade, so it grows in, and is gone when hidden.
        final shown = widget.disableAnimations
            ? (playerController.panel.showVideoController ? 1.0 : 0.0)
            : widget.panelVisibilityController.value;
        if (shown <= 0.02) return const SizedBox.shrink();
        return Transform.scale(
          scale: Curves.easeOutCubic.transform(shown),
          child: child,
        );
      },
      child: Observer(
        builder: (context) {
          if (playerController.panel.lockPanel) return const SizedBox.shrink();
          final playing = playerController.playback.playing;
          final waiting =
              playerController.playback.isBuffering ||
              videoPageController.loading;
          return Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              button(
                'Back 10 seconds',
                skip,
                Icon(
                  Icons.replay_10_rounded,
                  color: Colors.white,
                  size: skip * 0.54,
                ),
                () => skipBy(-10),
              ),
              SizedBox(width: compact ? 28 : 56),
              button(
                playing ? 'Pause' : 'Play',
                play,
                waiting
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
                () {
                  HapticFeedback.lightImpact();
                  playerController.playOrPause();
                },
              ),
              SizedBox(width: compact ? 28 : 56),
              button(
                'Forward 10 seconds',
                skip,
                Icon(
                  Icons.forward_10_rounded,
                  color: Colors.white,
                  size: skip * 0.54,
                ),
                () => skipBy(10),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBottomControls(bool compact) => SafeArea(
    top: false,
    bottom: !compact && widget.fillsWindow,
    left: !compact && widget.fillsWindow,
    right: !compact && widget.fillsWindow,
    child: PlayerPanelHoldMouseRegion(
      acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
      cursor:
          (videoPageController.isFullscreen &&
              !playerController.panel.showVideoController)
          ? SystemMouseCursors.none
          : SystemMouseCursors.basic,
      child: PlayerTransportBar(
        compact: compact,
        // Play and pause live in the glass buttons in the middle.
        playPause: SizedBox(width: compact ? 14 : 0),
        nextEpisode: IconButton(
          color: Colors.white,
          icon: const Icon(Icons.skip_next_rounded),
          tooltip: 'Next episode',
          onPressed: widget.onNextEpisode,
        ),
        // Playback ticks only rebuild the progress bar and its time labels.
        progressBuilder: ({required sideLabels}) => Observer(
          builder: (context) => PlayerProgressBar(
            sideLabels: sideLabels,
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
        timeLabel: Observer(
          builder: (context) => Text(
            '${compact ? '    ' : ''}${durationToString(playerController.playback.currentPosition)} / ${durationToString(playerController.playback.duration)}',
            style: TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontFeatures: [FontFeature.tabularFigures()],
            ),
          ),
        ),
        controls: compact ? const SizedBox.shrink() : _wideControls,
        fullscreen: _buildFullscreenButton(compact),
      ),
    ),
  );

  Widget _buildFullscreenButton(bool compact) {
    if (widget.fillsWindow && !videoPageController.isFullscreen) {
      return const SizedBox.shrink();
    }
    return IconButton(
      color: Colors.white,
      icon: Icon(
        videoPageController.isFullscreen
            ? Icons.fullscreen_exit_rounded
            : Icons.fullscreen_rounded,
      ),
      tooltip: videoPageController.isFullscreen
          ? 'Exit full screen'
          : 'Full screen',
      onPressed: widget.handleFullscreen,
    );
  }

  Widget _buildTopControls(bool compact) {
    return SafeArea(
      top: false,
      bottom: false,
      left: !compact && widget.fillsWindow,
      right: !compact && widget.fillsWindow,
      child: PlayerPanelHoldMouseRegion(
        acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
        cursor:
            (videoPageController.isFullscreen &&
                !playerController.panel.showVideoController)
            ? SystemMouseCursors.none
            : SystemMouseCursors.basic,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Row(
            children: [
              GlassPress(
                label: 'Back',
                onPressed: widget.onBackPressed,
                child: const Glass(
                  style: GlassStyle.clear,
                  child: SizedBox.square(
                    dimension: 44,
                    child: Icon(
                      Icons.arrow_back_ios_new_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                ),
              ),
              Expanded(
                child: compact
                    ? const SizedBox(height: 40)
                    : Text(
                          '${videoPageController.title}  ·  ${videoPageController.roadList[videoPageController.selectedEpisode.road].identifier[videoPageController.selectedEpisode.episode - 1]}',
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Theme.of(context).textTheme.titleMedium
                              ?.copyWith(
                                color: Colors.white,
                                shadows: const [
                                  Shadow(
                                    color: Color(0x99000000),
                                    blurRadius: 8,
                                  ),
                                ],
                              ),
                        ),
              ),
              Glass(
                style: GlassStyle.clear,
                child: SizedBox(
                  height: 44,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _forwardButton(),
                      PlayerPanelHoldCollectButton(
                        acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
                        bangumiItem: videoPageController.bangumiItem,
                      ),
                      PlayerPanelHoldMenuAnchor(
                        acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
                        onVisibilityChanged: widget.onMenuVisibilityChanged,
                        builder: (context, toggle) {
                          return IconButton(
                            onPressed: toggle,
                            tooltip: 'More options',
                            icon: const Icon(
                              Icons.more_vert,
                              color: Colors.white,
                            ),
                          );
                        },
                        menuChildren: [
                          if (compact) ...[
                            SubmenuButton(
                              menuChildren: _aspectRatioItems,
                              child: const Text('Aspect ratio'),
                            ),
                            SubmenuButton(
                              menuChildren: _speedItems,
                              child: const Text('Speed'),
                            ),
                            KazumiMenuItem(
                              onPressed: widget.showSuperResolutionDialog,
                              label: 'Upscaling',
                            ),
                            _syncPlayMenuItem,
                          ],
                          KazumiMenuItem(
                            onPressed: widget.showVideoInfo,
                            label: 'Video details',
                          ),
                          KazumiMenuItem(
                            onPressed: () {
                              // Renderers fetch the URL themselves: they cannot reach
                              // a file on this device or send the rule's Referer.
                              if (playerController.isLocalPlayback) {
                                KazumiDialog.showToast(
                                  message:
                                      'Not available for downloaded videos',
                                );
                                return;
                              }
                              if (playerController.referer.isNotEmpty) {
                                KazumiDialog.showToast(
                                  message: 'Not available for this source',
                                );
                                return;
                              }
                              final needRestart =
                                  playerController.playback.playing;
                              playerController.pause();
                              RemotePlay()
                                  .castVideo(
                                    playerController.videoUrl,
                                    title: playerController.mediaTitle,
                                  )
                                  .whenComplete(() {
                                    if (mounted && needRestart) {
                                      playerController.play();
                                    }
                                  });
                            },
                            label: 'Cast',
                          ),
                          KazumiMenuItem(
                            onPressed: playerController.launchExternalPlayer,
                            label: 'Apple player and AirPlay',
                          ),
                          SubmenuButton(
                            menuChildren: [
                              KazumiMenuItem(
                                onPressed: TimedShutdownService().cancel,
                                label: 'Off',
                                selected: !TimedShutdownService().isActive,
                              ),
                              for (final int minutes in [15, 30, 60])
                                KazumiMenuItem(
                                  onPressed: () {
                                    TimedShutdownService().start(
                                      minutes,
                                      onExpired: widget.pauseForTimedShutdown,
                                    );
                                    KazumiDialog.showToast(
                                      message:
                                          'Stopping in ${TimedShutdownService().formatMinutesToDisplay(minutes)}',
                                    );
                                  },
                                  label: '$minutes minutes',
                                  selected:
                                      TimedShutdownService().setMinutes ==
                                      minutes,
                                ),
                              KazumiMenuItem(
                                onPressed: () {
                                  TimedShutdownService.showCustomTimerDialog(
                                    onExpired: widget.pauseForTimedShutdown,
                                  );
                                },
                                label: 'Custom',
                              ),
                            ],
                            child: ValueListenableBuilder<int>(
                              valueListenable: TimedShutdownService()
                                  .remainingSecondsNotifier,
                              builder: (context, remainingSeconds, _) => Text(
                                remainingSeconds > 0
                                    ? "Sleep timer (${TimedShutdownService().formatRemainingTime()})"
                                    : "Sleep timer",
                              ),
                            ),
                          ),
                          if (!compact) _syncPlayMenuItem,
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget get _rightControls {
    return SafeArea(
      top: false,
      bottom: false,
      left: widget.fillsWindow,
      right: widget.fillsWindow,
      child: PlayerPanelHoldMouseRegion(
        acquirePlayerPanelHold: widget.acquirePlayerPanelHold,
        cursor: SystemMouseCursors.basic,
        child: Column(
          children: [
            const Spacer(),
            if (!playerController.panel.lockPanel)
              IconButton(
                icon: const Icon(
                  Icons.photo_camera_outlined,
                  color: Colors.white,
                ),
                tooltip: 'Screenshot',
                onPressed: widget.handleScreenShot,
              ),
            IconButton(
              icon: Icon(
                playerController.panel.lockPanel
                    ? Icons.lock_outline
                    : Icons.lock_open,
                color: Colors.white,
              ),
              tooltip: playerController.panel.lockPanel
                  ? 'Unlock controls'
                  : 'Lock controls',
              onPressed: () {
                playerController.panel.lockPanel =
                    !playerController.panel.lockPanel;
              },
            ),
            const Spacer(),
          ],
        ),
      ),
    );
  }
}
