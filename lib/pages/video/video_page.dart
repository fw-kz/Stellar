import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:screen_brightness_platform_interface/screen_brightness_platform_interface.dart';

import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/media_error_widget.dart';
import 'package:kazumi/modules/download/download_module.dart';
import 'package:kazumi/navigation.dart';
import 'package:kazumi/pages/download/download_controller.dart';
import 'package:kazumi/pages/download/download_episode_sheet.dart';
import 'package:kazumi/pages/history/history_controller.dart';
import 'package:kazumi/pages/player/episode_comments_sheet.dart';
import 'package:kazumi/pages/player/pane/episodes_pane.dart';
import 'package:kazumi/pages/player/pane/options_pane.dart';
import 'package:kazumi/bean/widget/pane.dart';
import 'package:kazumi/pages/player/pane/player_pane_host.dart';
import 'package:kazumi/pages/player/pane/speed_pane.dart';
import 'package:kazumi/pages/player/pane/upscaling_pane.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:kazumi/pages/player/player_glass.dart';
import 'package:kazumi/pages/player/player_item.dart';
import 'package:kazumi/pages/player/syncplay_sheet.dart';
import 'package:kazumi/pages/player/video_details_sheet.dart';
import 'package:kazumi/pages/video/episode_selection_panel.dart';
import 'package:kazumi/pages/video/video_controller.dart';
import 'package:kazumi/pages/video/video_playback_args.dart';
import 'package:kazumi/pages/video/video_page_layout.dart';
import 'package:kazumi/pages/video/video_system_bars.dart';
import 'package:kazumi/services/player/remote.dart';
import 'package:kazumi/services/player/timed_shutdown_service.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/episode_url.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class VideoPage extends StatefulWidget {
  const VideoPage({
    super.key,
    required this.args,
    required this.playerController,
    required this.videoPageController,
    required this.historyController,
    required this.downloadController,
  });

  final VideoPlaybackArgs args;
  final PlayerController playerController;
  final VideoPageController videoPageController;
  final HistoryController historyController;
  final DownloadController downloadController;

  @override
  State<VideoPage> createState() => _VideoPageState();
}

class _VideoPageState extends State<VideoPage>
    with SingleTickerProviderStateMixin {
  PlayerController get playerController => widget.playerController;
  VideoPageController get videoPageController => widget.videoPageController;
  bool _didInitializePlayback = false;
  bool _isExiting = false;
  HistoryController get historyController => widget.historyController;
  DownloadController get downloadController => widget.downloadController;
  late bool playResume;
  bool showDebugLog = false;
  List<String> webviewLogLines = [];
  StreamSubscription<String>? _logSubscription;
  final FocusNode keyboardFocus =
      FocusNode(debugLabel: 'Video player shortcut scope');

  final _episodePanelKey = GlobalKey<EpisodeSelectionPanelState>();
  late TabController tabController;

  late final bool disableAnimations;

  late ModalRoute<Object?> _route;

  static const Duration _offlinePlayerInitDelay = Duration(milliseconds: 400);

  @override
  void initState() {
    super.initState();
    videoPageController.applyPlaybackArgs(widget.args);

    tabController = TabController(length: 2, vsync: this);

    playResume = GStorage.getSetting(SettingsKeys.playResume);
    disableAnimations =
        GStorage.getSetting(SettingsKeys.playerDisableAnimations);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_didInitializePlayback) {
      return;
    }
    _didInitializePlayback = true;
    _route = ModalRoute.of(context)!;
    closeOnExternalNavigation(_route);
    videoPageController.fullscreen.attach(_route);
    _initializePlayback();
  }

  void _initializePlayback() {
    if (videoPageController.isOfflineMode) {
      _initOfflineMode();
    } else {
      _initOnlineMode();
    }
  }

  void _initOfflineMode() {
    final identity = videoPageController.currentHistoryIdentity;
    videoPageController.historyOffset = identity == null
        ? 0
        : videoPageController.getHistoryOffsetFor(identity);
    _revealCurrentEpisode();

    WidgetsBinding.instance.addPostFrameCallback((_) async {
      await Future.delayed(_offlinePlayerInitDelay);
      if (!mounted) {
        return;
      }

      await changeEpisode(
        videoPageController.selectedEpisode.episode,
        currentRoad: videoPageController.selectedEpisode.road,
        offset: videoPageController.historyOffset,
      );
    });
  }

  void _initOnlineMode() {
    videoPageController.historyOffset = 0;

    var progress = historyController.lastWatching(
        videoPageController.bangumiItem,
        videoPageController.currentPlugin.name);
    if (progress != null) {
      if (videoPageController.roadList.length > progress.road) {
        if (videoPageController.roadList[progress.road].data.length >=
            progress.episode) {
          videoPageController.resetEpisodeState(
            episode: progress.episode,
            road: progress.road,
          );
          if (playResume) {
            videoPageController.historyOffset = progress.progress.inSeconds;
          }
        }
      }
    }
    final wanted = switch (widget.args) {
      OnlineVideoPlaybackArgs(episode: final number?) => locateEpisode(
          videoPageController.roadList,
          number,
          preferredRoad: progress?.road ?? 0,
        ),
      _ => null,
    };
    if (wanted != null) {
      videoPageController.resetEpisodeState(
        episode: wanted.episode,
        road: wanted.road,
      );
      videoPageController.historyOffset = playResume
          ? historyController
                  .findProgress(
                    videoPageController.bangumiItem,
                    videoPageController.currentPlugin.name,
                    wanted.episode,
                  )
                  ?.progress
                  .inSeconds ??
              0
          : 0;
    }
    _revealCurrentEpisode();

    _logSubscription = videoPageController.logStream.listen((log) {
      if (mounted) {
        setState(() {
          webviewLogLines.add(log);
          if (webviewLogLines.length > 100) {
            webviewLogLines.removeAt(0);
          }
        });
      }
    });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) {
        return;
      }
      changeEpisode(videoPageController.selectedEpisode.episode,
          currentRoad: videoPageController.selectedEpisode.road,
          offset: videoPageController.historyOffset);
    });
  }

  @override
  void dispose() {
    clearExternalNavigationMark(_route);
    try {
      _logSubscription?.cancel();
    } catch (_) {}
    try {
      ScreenBrightnessPlatform.instance.resetApplicationScreenBrightness();
    } catch (_) {}
    unawaited(videoPageController.fullscreen.close());
    keyboardFocus.dispose();
    tabController.dispose();
    TimedShutdownService().cancel();
    super.dispose();
  }

  void _toggleDebugConsole() {
    setState(() {
      showDebugLog = !showDebugLog;
    });
  }

  Future<void> changeEpisode(int episode,
      {int currentRoad = 0, int offset = 0}) async {
    if (!mounted || _isExiting) {
      return;
    }
    setState(() {
      webviewLogLines.clear();
      showDebugLog = false;
    });
    await videoPageController.changeEpisode(episode,
        currentRoad: currentRoad,
        offset: offset,
        playerController: playerController);
  }

  void _revealCurrentEpisode() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _episodePanelKey.currentState?.revealCurrentEpisode();
    });
  }

  /// On the glass over the picture, or in a sheet while the phone is upright.
  void _openPane(PlayerPane pane, {required bool overPicture}) {
    if (overPicture) {
      playerController.panel.pane = pane;
      return;
    }
    unawaited(showPaneSheet(
      context,
      _buildPane(pane, overPicture: false),
      // The picture stays as bright as it is.
      barrierColor: Colors.transparent,
    ));
  }

  Widget _buildPane(PlayerPane pane, {required bool overPicture}) =>
      switch (pane) {
        PlayerPane.upscaling =>
          UpscalingPane(playerController: playerController),
        PlayerPane.speed => SpeedPane(playerController: playerController),
        PlayerPane.episodes => Observer(
            builder: (context) => EpisodesPane(
              title: videoPageController.title,
              roads: videoPageController.roadList,
              playing: videoPageController.selectedEpisode,
              downloads: _downloads,
              onSelected: (episode, road) {
                playerController.panel.pane = null;
                _selectEpisode(episode, road);
              },
              onDownload: videoPageController.isOfflineMode
                  ? null
                  : (road) {
                      playerController.panel.pane = null;
                      _showDownloads(road);
                    },
            ),
          ),
        PlayerPane.options => OptionsPane(
            playerController: playerController,
            withPicture: !overPicture,
            onVideoDetails: () => showVideoDetailsSheet(
              context,
              playerController: playerController,
            ),
            onWatchTogether: () => showSyncPlaySheet(
              context,
              playerController: playerController,
              changeEpisode: changeEpisode,
            ),
            onCast: _cast,
            onTimerExpired: pauseForTimedShutdown,
          ),
      };

  void _cast() {
    // Renderers fetch the URL themselves: they cannot reach a file on this
    // device or send the rule's Referer.
    if (playerController.isLocalPlayback) {
      KazumiDialog.showToast(message: 'Not available for downloaded videos');
      return;
    }
    if (playerController.referer.isNotEmpty) {
      KazumiDialog.showToast(message: 'Not available for this source');
      return;
    }
    final wasPlaying = playerController.playback.playing;
    playerController.pause();
    unawaited(
      RemotePlay()
          .castVideo(
            playerController.videoUrl,
            title: playerController.mediaTitle,
          )
          .whenComplete(() {
            if (mounted && wasPlaying) playerController.play();
          }),
    );
  }

  void _onBackPressed() {
    unawaited(Navigator.of(context).maybePop());
  }

  void pauseForTimedShutdown() {
    if (playerController.playback.playing) {
      playerController.pause();
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      onPopInvokedWithResult: (bool didPop, Object? result) {
        if (didPop) {
          setState(() => _isExiting = true);
          playerController.beginShutdown();
        }
      },
      child: Observer(builder: (context) {
        return VideoSystemBars(
          fullscreen: videoPageController.isFullscreen,
          child: Scaffold(
            body: VideoPageLayout(
              fullscreen: videoPageController.isFullscreen,
              playerBuilder: (fillsWindow) => ColoredBox(
                color: Colors.black,
                child: Focus(
                  focusNode: keyboardFocus,
                  autofocus: true,
                  // Cleanup resets loading while the route is still visible.
                  child: _isExiting
                      ? const SizedBox.expand()
                      : Observer(builder: (_) => _buildPlayerBody(fillsWindow)),
                ),
              ),
              tabs: _buildTabBody(),
              pane: PlayerPaneHost(
                panel: playerController.panel,
                disableAnimations: disableAnimations,
                builder: (pane) => _buildPane(pane, overPicture: true),
              ),
            ),
          ),
        );
      }),
    );
  }

  Widget _buildPlayerBody(bool fillsWindow) {
    final bool playerLoading = playerController.playback.loading;
    return Stack(
      children: [
        Positioned.fill(
          child: Stack(
            children: [
              if (videoPageController.loading ||
                  playerLoading ||
                  videoPageController.errorMessage != null)
                Container(
                  color: Colors.black,
                  child: Observer(builder: (context) {
                    final errorMessage = videoPageController.errorMessage;
                    if (errorMessage != null) {
                      return MediaErrorWidget(
                        title: 'Can\'t play right now',
                        errMsg: errorMessage,
                        icon: SF.videoOff,
                      );
                    }
                    return Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          LoadingIndicator(
                              color: Theme.of(context)
                                  .colorScheme
                                  .tertiaryContainer),
                          const SizedBox(height: 10),
                          Text(
                            videoPageController.loading
                                ? 'Finding the video'
                                : 'Video found, loading the player',
                            style: const TextStyle(color: Colors.white),
                          ),
                        ],
                      ),
                    );
                  }),
                ),
              Visibility(
                visible: (videoPageController.loading || playerLoading) &&
                    showDebugLog,
                child: Container(
                  color: Colors.black,
                  child: Align(
                    alignment: Alignment.center,
                    child: ListView.builder(
                      shrinkWrap: true,
                      itemCount: webviewLogLines.length,
                      itemBuilder: (context, index) {
                        return Text(
                          webviewLogLines[index],
                          style: const TextStyle(
                            color: Colors.white,
                          ),
                          textAlign: TextAlign.center,
                        );
                      },
                    ),
                  ),
                ),
              ),
              if (playerLoading) _buildLoadingButtons(fillsWindow),
            ],
          ),
        ),
        Positioned.fill(
          child: playerLoading
              ? const SizedBox.shrink()
              : PlayerItem(
                  fillsWindow: fillsWindow,
                  playerController: playerController,
                  videoPageController: videoPageController,
                  openPane: (pane) =>
                      _openPane(pane, overPicture: fillsWindow),
                  changeEpisode: changeEpisode,
                  onBackPressed: _onBackPressed,
                  keyboardFocus: keyboardFocus,
                  disableAnimations: disableAnimations,
                ),
        ),
      ],
    );
  }

  /// The buttons a player that isn't there yet can't draw.
  Widget _buildLoadingButtons(bool wide) {
    final size = wide ? 46.0 : 40.0;
    Widget action(IconData icon, String label, VoidCallback onPressed) =>
        PlayerGlassAction(
          label: label,
          width: size,
          onPressed: onPressed,
          child: SFIcon(icon, size: 22, color: Colors.white),
        );
    return Positioned(
      left: 0,
      top: wide ? 14 : 8,
      right: 0,
      child: SafeArea(
        top: false,
        bottom: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              PlayerGlassCircle(
                label: 'Back',
                size: size,
                onPressed: _onBackPressed,
                child: const SFIcon(SF.back, size: 22, color: Colors.white),
              ),
              const Spacer(),
              PlayerGlassCapsule(
                height: size,
                children: [
                  action(SF.refresh, 'Try again', () {
                    final selection = videoPageController.selectedEpisode;
                    changeEpisode(
                      selection.episode,
                      currentRoad: selection.road,
                    );
                  }),
                  if (wide)
                    action(
                      SF.playlist,
                      'Episodes',
                      () => _openPane(PlayerPane.episodes, overPicture: true),
                    ),
                  action(SF.bug, 'Details for developers', _toggleDebugConsole),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// By [episodeUrlKey], for the source that is playing.
  Map<String, DownloadEpisode> get _downloads {
    final downloads = <String, DownloadEpisode>{};
    if (videoPageController.isOfflineMode) return downloads;
    for (final record in downloadController.records) {
      if (record.bangumiId != videoPageController.bangumiItem.id ||
          record.pluginName != videoPageController.currentPlugin.name) {
        continue;
      }
      for (final episode in record.episodes.values) {
        if (episode.episodePageUrl.isNotEmpty) {
          downloads[episodeUrlKey(episode.episodePageUrl)] = episode;
        } else if (episode.road >= 0 &&
            episode.road < videoPageController.roadList.length) {
          // Older records have no URL; only match within their own road.
          final urls = videoPageController.roadList[episode.road].data;
          if (episode.episodeNumber > 0 &&
              episode.episodeNumber <= urls.length) {
            downloads[episodeUrlKey(urls[episode.episodeNumber - 1])] = episode;
          }
        }
      }
    }
    return downloads;
  }

  void _selectEpisode(int episode, int road) {
    final playing = videoPageController.selectedEpisode;
    if (episode == playing.episode && road == playing.road) return;
    unawaited(changeEpisode(episode, currentRoad: road));
  }

  void _showDownloads(int road) => unawaited(
        showAdaptiveBottomSheet<void>(
          context: context,
          builder: (context) => DownloadEpisodeSheet(
            road: road,
            videoPageController: videoPageController,
          ),
        ),
      );

  Widget get episodePanel => Observer(
        builder: (context) => EpisodeSelectionPanel(
          key: _episodePanelKey,
          title: videoPageController.title,
          roads: videoPageController.roadList,
          selectedRoad: videoPageController.selectedEpisode.road,
          selectedEpisode: videoPageController.selectedEpisode.episode,
          downloads: _downloads,
          isOffline: videoPageController.isOfflineMode,
          onEpisodeSelected: _selectEpisode,
          onDownload: _showDownloads,
        ),
      );

  Widget _buildTabBody() {
    final colors = Theme.of(context).colorScheme;
    final int episodeNum = videoPageController.commentsEpisode;

    Widget body = ColoredBox(
      color: colors.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: TabBarView(
              physics: const NeverScrollableScrollPhysics(),
              controller: tabController,
              children: [
                episodePanel,
                EpisodeCommentsSheet(
                  episode: episodeNum,
                  selection: videoPageController.selectedEpisode,
                  videoPageController: videoPageController,
                ),
              ],
            ),
          ),
        ],
      ),
    );
    if (disableAnimations) {
      final child = body;
      body = Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child,
        ),
      );
    }
    return body;
  }
}
