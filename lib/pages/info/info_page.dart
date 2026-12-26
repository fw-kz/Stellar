import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/collect_button.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/bean/widget/title_block.dart';
import 'package:kazumi/bean/widget/title_logo.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/info/info_actions_menu.dart';
import 'package:kazumi/pages/info/info_controller.dart';
import 'package:kazumi/pages/info/info_tabview.dart';
import 'package:kazumi/pages/info/rating_review_dialog.dart';
import 'package:kazumi/pages/info/source_sheet.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/bean/widget/artwork_fade.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/modules/history/history_module.dart';
import 'package:kazumi/pages/history/history_controller.dart';
import 'package:kazumi/pages/info/episode_section.dart';
import 'package:kazumi/services/player/history_playback_service.dart';
import 'package:kazumi/services/plugin/rule_engine_models.dart'
    show RuleCancelToken;
import 'package:kazumi/services/show_details_service.dart';
import 'package:kazumi/utils/show_palette.dart';
import 'package:kazumi/utils/theme.dart';

class InfoPage extends StatefulWidget {
  const InfoPage({
    super.key,
    required this.inputBangumiItem,
    required this.infoController,
    required this.pluginsController,
  });

  final BangumiItem inputBangumiItem;
  final InfoController infoController;
  final PluginsController pluginsController;

  @override
  State<InfoPage> createState() => _InfoPageState();
}

class _InfoPageState extends State<InfoPage>
    with SingleTickerProviderStateMixin, KazumiDialogOwner {
  static const List<String> _infoTabs = <String>[
    'Overview',
    'Characters',
    'Related',
    'Staff',
  ];
  static const Duration _minimumBangumiInfoLoadingDuration =
      Duration(milliseconds: 600);

  InfoController get infoController => widget.infoController;
  late final TabController infoTabController;
  late final bool showRating;

  bool commentsIsLoading = false;
  bool charactersIsLoading = false;
  bool commentsQueryTimeout = false;
  bool commentsHasLoaded = false;
  bool charactersQueryTimeout = false;
  bool charactersIsEmpty = false;
  bool staffIsLoading = false;
  bool staffQueryTimeout = false;
  bool staffIsEmpty = false;
  bool _showBangumiInfoSkeleton = false;

  final _historyController = inject<HistoryController>();
  final _playback = inject<HistoryPlaybackService>();
  List<EpisodeInfo>? _episodes;
  bool _newestFirst = false;

  late String? _colour = widget.inputBangumiItem.images['color'];
  late ShowPalette _palette =
      ShowPalette.parse(_colour) ?? ShowPalette.neutral;

  /// What was loaded on the way is shown once the page is open, as building it
  /// earlier would make the movement stutter.
  final _opened = Future<void>.delayed(PageMotion.settled);

  bool get _isShowingBangumiInfoSkeleton =>
      infoController.isLoading || _showBangumiInfoSkeleton;

  bool _needsBangumiInfoRefresh(BangumiItem bangumiItem) {
    final votesCount = bangumiItem.votesCount;
    final missingVoteDistribution =
        votesCount.isEmpty || bangumiItem.votes <= 0 || votesCount.length < 10;
    return bangumiItem.summary == '' || missingVoteDistribution;
  }

  Future<void> loadCharacters() async {
    if (charactersIsLoading) return;
    setState(() {
      charactersIsLoading = true;
      charactersQueryTimeout = false;
      charactersIsEmpty = false;
    });
    try {
      await infoController
          .queryBangumiCharactersByID(infoController.bangumiItem.id);
      if (mounted) {
        setState(() {
          charactersIsLoading = false;
          if (infoController.characterList.isEmpty) {
            charactersIsEmpty = true;
          }
        });
      }
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load characters', error: e);
      if (mounted) {
        setState(() {
          charactersIsLoading = false;
          charactersQueryTimeout = true;
        });
      }
    }
  }

  Future<void> loadStaff() async {
    if (staffIsLoading) return;
    setState(() {
      staffIsLoading = true;
      staffQueryTimeout = false;
      staffIsEmpty = false;
    });
    try {
      await infoController
          .queryBangumiStaffsByID(infoController.bangumiItem.id);
      if (mounted) {
        setState(() {
          staffIsLoading = false;
          if (infoController.staffList.isEmpty) {
            staffIsEmpty = true;
          }
        });
      }
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load staff', error: e);
      if (mounted) {
        setState(() {
          staffIsLoading = false;
          staffQueryTimeout = true;
        });
      }
    }
  }

  Future<void> loadRelations() async {
    try {
      await infoController
          .queryBangumiRelationsByID(infoController.bangumiItem.id);
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load relations', error: e);
    }
  }

  Future<void> loadMoreComments({bool loadMore = false}) async {
    if (commentsIsLoading) return;
    setState(() {
      commentsIsLoading = true;
      commentsQueryTimeout = false;
    });
    try {
      await infoController.queryBangumiCommentsByID(
          infoController.bangumiItem.id,
          refresh: !loadMore);
      if (mounted) {
        setState(() {
          commentsIsLoading = false;
          commentsHasLoaded = true;
        });
      }
    } catch (e) {
      KazumiLogger().e('InfoPage: failed to load comments', error: e);
      if (mounted) {
        setState(() {
          commentsIsLoading = false;
          commentsQueryTimeout = true;
        });
      }
    }
  }

  Future<void> _openReviewEditor() async {
    if (dialogs.isRunning) return;
    if (!infoController.reviewsEnabled) {
      KazumiDialog.showToast(message: 'Turn on Bangumi sync first');
      return;
    }
    final localType = infoController.collectController.getCollectType(
      infoController.bangumiItem,
    );
    if (localType == 0) {
      KazumiDialog.showToast(message: 'Add it to your library first');
      return;
    }
    await dialogs.run((task) async {
      final submit = infoController.reviewSubmitter(localType);
      final draft = await task.loading(
        action: infoController.loadReview,
        message: 'Loading the latest reviews…',
        barrierDismissible: false,
      );
      final editing = draft?.hasReviewContent ?? false;
      final submitted = await task.wait(
        showRatingReviewDialog(
          context,
          bangumiItem: infoController.bangumiItem,
          interest: draft,
          onSubmit: submit,
        ),
      );
      if (submitted == true && mounted) {
        KazumiDialog.showToast(
          context: context,
          message: editing ? 'Review updated' : 'Review posted',
        );
      }
    }, errorMessage: 'Couldn\'t load the latest reviews. Try again later');
  }

  @override
  void initState() {
    super.initState();
    infoController.bangumiItem = widget.inputBangumiItem;
    _historyController.init();
    infoController.characterList.clear();
    infoController.clearComments();
    infoController.staffList.clear();
    infoController.clearRelations();
    infoController.pluginSearchResponseList.clear();
    if (_needsBangumiInfoRefresh(infoController.bangumiItem)) {
      _showBangumiInfoSkeleton = true;
      _loadBangumiInfo().whenComplete(() {
        if (!mounted) return;
        _loadEpisodes();
        _findPalette();
      });
    } else if (infoController.reviewsEnabled) {
      unawaited(
        infoController.loadReview().catchError((Object error) {
          KazumiLogger().w(
            'InfoPage: personal review refresh failed',
            error: error,
          );
          return null;
        }),
      );
    }
    if (!_showBangumiInfoSkeleton) {
      _loadEpisodes();
      _findPalette();
    }
    infoTabController = TabController(length: _infoTabs.length, vsync: this);
    showRating = GStorage.getSetting(SettingsKeys.showRating);
    infoTabController.addListener(onInfoTabChanged);
  }

  void onInfoTabChanged() {
    final index = infoTabController.index;
    if (index == 1 &&
        infoController.characterList.isEmpty &&
        !charactersIsLoading &&
        !charactersIsEmpty &&
        !charactersQueryTimeout) {
      loadCharacters();
    }
    if (index == 2 && infoController.canLoadRelations) {
      loadRelations();
    }
    if (index == 3 &&
        infoController.staffList.isEmpty &&
        !staffIsLoading &&
        !staffIsEmpty &&
        !staffQueryTimeout) {
      loadStaff();
    }
  }

  @override
  void dispose() {
    infoTabController.removeListener(onInfoTabChanged);
    infoController.characterList.clear();
    infoController.clearComments();
    infoController.staffList.clear();
    infoController.clearRelations();
    infoController.pluginSearchResponseList.clear();
    infoTabController.dispose();
    super.dispose();
  }

  Future<void> _loadBangumiInfo() async {
    final loadingStartedAt = DateTime.now();
    try {
      // Attach metadata without replacing rendered image URLs.
      await infoController.queryBangumiInfoByID(
        infoController.bangumiItem.id,
        type: 'attach',
      );
    } catch (e) {
      KazumiLogger()
          .e('InfoPage: failed to query bangumi info by ID', error: e);
    } finally {
      if (mounted) {
        await _waitForMinimumBangumiInfoLoadingDuration(loadingStartedAt);
      }
      if (mounted) {
        setState(() {
          _showBangumiInfoSkeleton = false;
        });
      }
    }
  }

  Future<void> _loadEpisodes() async {
    final item = infoController.bangumiItem;
    final total =
        int.tryParse(RegExp(r'^\d+').stringMatch(item.info) ?? '');
    final episodes = await ShowDetailsService.episodes(item.id, total: total);
    await _opened;
    if (mounted) setState(() => _episodes = episodes);
  }

  /// This show's history, newest first.
  List<History> get _history => [
        for (final history in _historyController.histories)
          if (history.bangumiItem.id == infoController.bangumiItem.id) history,
      ];

  /// Where it was last streamed from, if that source is still installed.
  History? get _lastSource => _history
      .where((history) =>
          HistoryEntryKind.normalize(history.entryKind) ==
              HistoryEntryKind.online &&
          widget.pluginsController.pluginList
              .any((plugin) => plugin.name == history.adapterName))
      .firstOrNull;

  WatchedEpisodes get _watched {
    final history = _history;
    return WatchedEpisodes(
      watched: {for (final entry in history) ...entry.progresses.keys},
      last: history.firstOrNull?.lastWatchEpisode,
    );
  }

  /// Plays from the source used last time, or asks which one to use.
  Future<void> _play([int? episode]) async {
    final last = _lastSource;
    if (last == null) return _chooseSource(episode);
    if (dialogs.isRunning) return;
    await dialogs.run((task) async {
      final cancelToken = RuleCancelToken();
      final result = await task.loading(
        message: 'Loading',
        onCancel: cancelToken.cancel,
        action: () => _playback.open(last,
            cancelToken: cancelToken, episode: episode),
      );
      switch (result) {
        case HistoryPlaybackReady(:final args):
          task.withContext(
              (context) => context.pushNamed('/video/', arguments: args));
        case HistoryPlaybackUnavailable():
          KazumiDialog.showToast(
              message: '${last.adapterName} didn\'t answer. Choose another source');
          _chooseSource(episode);
      }
    }, errorMessage: 'Can\'t play right now. Try again later');
  }

  void _chooseSource([int? episode]) {
    if (widget.pluginsController.pluginList.isEmpty) {
      KazumiDialog.showToast(
        message: 'Add a community source to start watching',
        showActionButton: true,
        actionLabel: 'Add source',
        onActionPressed: () {
          if (mounted) context.pushNamed('/settings/plugin/');
        },
        duration: const Duration(seconds: 4),
      );
      return;
    }
    showAdaptiveBottomSheet<void>(
      context: context,
      maxHeightFactor: 0.88,
      builder: (_) =>
          SourceSheet(infoController: infoController, episode: episode),
    );
  }

  /// AniList gives most covers a colour; the rest are read from the picture.
  Future<void> _findPalette() async {
    final item = infoController.bangumiItem;
    final colour = item.images['color'];
    var palette = ShowPalette.parse(colour);
    if (palette != null && colour == _colour) return;
    _colour = colour;
    final cover = item.images['medium'] ?? item.images['large'] ?? '';
    await _opened;
    if (palette == null && cover.isNotEmpty) {
      try {
        final scheme = await ColorScheme.fromImageProvider(
          provider: CachedNetworkImageProvider(cover),
          dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
        );
        palette = ShowPalette.from(scheme.primary);
      } catch (_) {
        // Stays grey.
      }
    }
    if (mounted && palette != null) setState(() => _palette = palette!);
  }

  Future<void> _waitForMinimumBangumiInfoLoadingDuration(
      DateTime loadingStartedAt) async {
    final elapsed = DateTime.now().difference(loadingStartedAt);
    final remaining = _minimumBangumiInfoLoadingDuration - elapsed;
    if (remaining > Duration.zero) {
      await Future.delayed(remaining);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: showTheme(Theme.of(context), _palette),
      child: PullToClose(child: Builder(builder: _page)),
    );
  }

  Widget _page(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Scaffold(
      body: EdgeBlur(
        bottom: bottom + 24,
        child: NestedScrollView(
        headerSliverBuilder: (BuildContext context, bool innerBoxIsScrolled) {
          return <Widget>[
            SliverOverlapAbsorber(
              handle: NestedScrollView.sliverOverlapAbsorberHandleFor(context),
              sliver: SliverAppBar(
                pinned: true,
                stretch: true,
                automaticallyImplyLeading: false,
                scrolledUnderElevation: 0,
                backgroundColor: Theme.of(context).scaffoldBackgroundColor,
                leadingWidth: 68,
                leading: FadeTransition(
                  opacity: ZoomCard.openedOf(context),
                  child: Center(
                      child: GlassIconButton.back(() => context.maybePop())),
                ),
                title: innerBoxIsScrolled
                    ? Text(
                        infoController.bangumiItem.nameCn == ''
                            ? infoController.bangumiItem.name
                            : infoController.bangumiItem.nameCn,
                        style: Theme.of(context).textTheme.titleMedium,
                      )
                    : null,
                centerTitle: true,
                actions: [
                  FadeTransition(
                    opacity: ZoomCard.openedOf(context),
                    child: Row(
                      children: [
                        CollectButton.glass(
                            bangumiItem: infoController.bangumiItem),
                        const SizedBox(width: 10),
                        InfoActionsMenu(
                            bangumiItem: infoController.bangumiItem),
                        const SizedBox(width: 16),
                      ],
                    ),
                  ),
                ],
                expandedHeight:
                    AppDesign.heroHeight(MediaQuery.sizeOf(context).height),
                flexibleSpace: FlexibleSpaceBar(
                  collapseMode: CollapseMode.pin,
                  stretchModes: const [StretchMode.zoomBackground],
                  background: Padding(
                    padding: const EdgeInsets.only(bottom: kTextTabBarHeight),
                    child: Observer(
                      builder: (_) => _TitleHeader(
                        item: infoController.bangumiItem,
                        showRating: showRating,
                        playLabel: _playLabel,
                        onPlay: _play,
                      ),
                    ),
                  ),
                ),
                forceElevated: false,
                bottom: TabBar(
                  controller: infoTabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.center,
                  dividerHeight: 0,
                  tabs: _infoTabs.map((name) => Tab(text: name)).toList(),
                ),
              ),
            ),
          ];
        },
        body: Observer(builder: (context) {
          final showBangumiInfoSkeleton = _isShowingBangumiInfoSkeleton;
          return InfoTabView(
            tabController: infoTabController,
            bangumiItem: infoController.bangumiItem,
            interest: infoController.interest,
            commentsQueryTimeout: commentsQueryTimeout,
            commentsHasLoaded: commentsHasLoaded,
            charactersQueryTimeout: charactersQueryTimeout,
            charactersIsEmpty: charactersIsEmpty,
            staffQueryTimeout: staffQueryTimeout,
            staffIsEmpty: staffIsEmpty,
            loadMoreComments: loadMoreComments,
            loadCharacters: loadCharacters,
            loadStaff: loadStaff,
            commentsList: infoController.commentsList.toList(growable: false),
            commentsIsLoading: commentsIsLoading,
            onWriteReview: _openReviewEditor,
            characterList: infoController.characterList,
            staffList: infoController.staffList,
            relationList: infoController.relationList,
            relationsIsLoading: infoController.relationsIsLoading,
            relationsQueryTimeout: infoController.relationsQueryTimeout,
            relationsHasLoaded: infoController.relationsHasLoaded,
            loadRelations: loadRelations,
            isLoading: showBangumiInfoSkeleton,
            episodeList: SliverLayoutBuilder(
              builder: (_, constraints) => SliverEpisodes(
                episodes: _episodes,
                watched: _watched,
                newestFirst: _newestFirst,
                inset: ((constraints.crossAxisExtent - 950) / 2)
                    .clamp(AppDesign.pageInset, double.infinity),
                onPlay: _play,
                onSort: () => setState(() => _newestFirst = !_newestFirst),
                onChangeSource: _chooseSource,
              ),
            ),
          );
        }),
      ),
      ),
    );
  }

  String get _playLabel {
    final last = _history.firstOrNull?.lastWatchEpisode;
    return last == null ? 'Play' : 'Resume episode $last';
  }
}

/// Full-bleed artwork with the title, Play button and synopsis over its fade.
class _TitleHeader extends StatelessWidget {
  const _TitleHeader({
    required this.item,
    required this.showRating,
    required this.onPlay,
    required this.playLabel,
  });

  final BangumiItem item;
  final bool showRating;
  final VoidCallback onPlay;
  final String playLabel;

  @override
  Widget build(BuildContext context) {
    final facts = [
      if (item.airDate.length >= 4) item.airDate.substring(0, 4),
      if (item.info.isNotEmpty) item.info,
      if (showRating && item.ratingScore > 0)
        '★ ${item.ratingScore.toStringAsFixed(1)}',
    ];
    final src = item.images['large'] ?? '';
    final title = _Collapsing(child: TitleLogo(item: item));
    final play = SizedBox(
      width: 400,
      child: PlayPill(
        onPressed: onPlay,
        label: playLabel,
        color: Theme.of(context).colorScheme.primary,
      ),
    );
    final opened = ZoomCard.openedOf(context);
    return ZoomPicture(
      builder: (context, size, card) => Stack(
        fit: StackFit.expand,
        children: [
          ArtworkFade(
            child: NetworkImgLayer(
              src: src,
              width: size.width,
              height: size.height,
              borderRadius: BorderRadius.zero,
              preview: card,
            ),
          ),
          TitleBlock(
            title: title,
            line: facts.join('  ·  '),
            // As narrow as the one on the big card to begin with.
            buttons: Padding(
              padding: EdgeInsets.only(
                right: card != null && card.width > size.width / 2
                    ? TitleBlock.sideButton *
                        size.width /
                        card.width *
                        (1 - opened.value)
                    : 0,
              ),
              child: Center(child: play),
            ),
          ),
        ],
      ),
    );
  }
}

/// Fades as the header collapses: gone before it reaches the buttons on top.
class _Collapsing extends StatelessWidget {
  const _Collapsing({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings =
        context.dependOnInheritedWidgetOfExactType<FlexibleSpaceBarSettings>();
    final shown = settings == null
        ? 1.0
        : ((settings.currentExtent - settings.minExtent - 190) / 70)
            .clamp(0.0, 1.0);
    return Opacity(opacity: shown, child: child);
  }
}
