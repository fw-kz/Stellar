import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/collect_button.dart';
import 'package:kazumi/bean/widget/error_widget.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/title_logo.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/history/history_module.dart';
import 'package:kazumi/pages/history/history_controller.dart';
import 'package:kazumi/pages/menu/route_visibility.dart';
import 'package:kazumi/pages/popular/popular_controller.dart';
import 'package:kazumi/services/player/history_playback_service.dart';
import 'package:kazumi/services/plugin/rule_engine_models.dart'
    show RuleCancelToken;
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/utils/theme.dart';
import 'package:kazumi/bean/widget/symbols.dart';

/// Discover: a featured carousel, Continue Watching, then a wall of posters.
class PopularPage extends StatefulWidget {
  const PopularPage({
    super.key,
    required this.controller,
    required this.historyController,
    required this.playbackService,
  });

  final PopularController controller;
  final HistoryController historyController;
  final HistoryPlaybackService playbackService;

  @override
  State<PopularPage> createState() => _PopularPageState();
}

class _PopularPageState extends State<PopularPage> with KazumiDialogOwner {
  static const _heroCount = 7;

  late final ScrollController _scroll;
  PopularController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController(initialScrollOffset: _controller.scrollOffset)
      ..addListener(_onScroll);
    widget.historyController.init();
    if (_controller.trendList.isEmpty) _controller.queryBangumiByTrend();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Coming back from the player: show the newest progress.
    if (!RouteVisibility.isCoveredOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.historyController.init();
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    _controller.scrollOffset = _scroll.offset;
    if (_scroll.position.extentAfter > 600 || _controller.isLoadingMore) return;
    if (_controller.currentTag.isEmpty) {
      _controller.queryBangumiByTrend();
    } else {
      _controller.queryBangumiByTag();
    }
  }

  Future<void> _selectTag(String tag) async {
    if (tag == _controller.currentTag) return;
    _controller.setCurrentTag(tag);
    if (tag.isNotEmpty) await _controller.queryBangumiByTag(type: 'init');
  }

  Future<void> _resume(History history) async {
    if (dialogs.isRunning) return;
    await dialogs.run((task) async {
      final cancelToken = RuleCancelToken();
      final result = await task.loading(
        message: 'Loading',
        onCancel: cancelToken.cancel,
        action: () =>
            widget.playbackService.open(history, cancelToken: cancelToken),
      );
      switch (result) {
        case HistoryPlaybackReady(:final args):
          task.withContext(
              (context) => context.pushNamed('/video/', arguments: args));
        case HistoryPlaybackUnavailable(:final reason):
          KazumiDialog.showToast(message: reason);
      }
    }, errorMessage: 'Can\'t resume right now. Try again later');
  }

  void _retry() => _controller.currentTag.isEmpty
      ? _controller.queryBangumiByTrend()
      : _controller.queryBangumiByTag(type: 'init');

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Observer(builder: (context) {
        final trending = _controller.trendList.toList();
        final tag = _controller.currentTag;
        final failed = _controller.isTimeOut && !_controller.isLoadingMore;
        final hero = trending.take(_heroCount).toList();
        final posters =
            tag.isEmpty ? trending.skip(_heroCount).toList() : _controller.bangumiList.toList();
        final history = widget.historyController.histories.take(12).toList();
        return CustomScrollView(
          controller: _scroll,
          slivers: [
            if (hero.isNotEmpty)
              SliverToBoxAdapter(child: HeroCarousel(items: hero))
            else if (failed)
              SliverFillRemaining(
                hasScrollBody: false,
                child: GeneralErrorWidget(
                  title: 'Couldn\'t load shows',
                  errMsg: 'Check your internet connection and try again.',
                  onRetry: _retry,
                ),
              )
            else
              SliverToBoxAdapter(
                child: Container(
                  height:
                      AppDesign.heroHeight(MediaQuery.sizeOf(context).height),
                  color: AppDesign.surface,
                ),
              ),
            if (history.isNotEmpty) ...[
              const _Heading('Continue Watching'),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 168,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    padding: AppDesign.rowInsets(context),
                    itemCount: history.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(width: AppDesign.posterSpacing),
                    itemBuilder: (_, index) => ContinueCard(
                      history: history[index],
                      onTap: () => _resume(history[index]),
                    ),
                  ),
                ),
              ),
            ],
            if (trending.isNotEmpty) ...[
              _Heading(tag.isEmpty ? 'Trending' : tag),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 40,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: AppDesign.rowInsets(context),
                    children: [
                      for (final name in ['', ...defaultAnimeTags])
                        _GenrePill(
                          label: name.isEmpty ? 'All' : name,
                          selected: name == tag,
                          onTap: () => _selectTag(name),
                        ),
                    ],
                  ),
                ),
              ),
              SliverPadding(
                padding: AppDesign.rowInsets(context, top: 16),
                sliver: SliverGrid.builder(
                  gridDelegate:
                      const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 156,
                    mainAxisSpacing: 16,
                    crossAxisSpacing: AppDesign.posterSpacing,
                    childAspectRatio: 2 / 3,
                  ),
                  itemCount: posters.length,
                  itemBuilder: (_, index) => PosterCard(item: posters[index]),
                ),
              ),
              if (failed && posters.isEmpty)
                SliverToBoxAdapter(
                  child: GeneralErrorWidget(
                    title: 'Couldn\'t load shows',
                    errMsg: 'Check your internet connection and try again.',
                    onRetry: _retry,
                  ),
                ),
            ],
            SliverToBoxAdapter(
              child: SizedBox(
                height: 72 + MediaQuery.paddingOf(context).bottom,
                child: _controller.isLoadingMore
                    ? const Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          padding: EdgeInsets.only(top: 20),
                          child: SizedBox.square(
                            dimension: 24,
                            child: CircularProgressIndicator(strokeWidth: 2.5),
                          ),
                        ),
                      )
                    : null,
              ),
            ),
          ],
        );
      }),
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.title);

  final String title;

  @override
  Widget build(BuildContext context) => SliverPadding(
        padding: AppDesign.rowInsets(context, top: 28, bottom: 12),
        sliver: SliverToBoxAdapter(
          child: Semantics(
            header: true,
            child: Text(title,
                style: Theme.of(context).textTheme.headlineSmall),
          ),
        ),
      );
}

class _GenrePill extends StatelessWidget {
  const _GenrePill(
      {required this.label, required this.selected, required this.onTap});

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 8),
        child: Material(
          color: selected ? Colors.white : const Color(0xFF1E1E1E),
          shape: const StadiumBorder(),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: Text(label,
                    style: TextStyle(
                        color: selected ? Colors.black : Colors.white,
                        fontSize: 14,
                        fontWeight: FontWeight.w600)),
              ),
            ),
          ),
        ),
      );
}

/// A bare 2:3 poster with a hairline edge.
class PosterCard extends StatelessWidget {
  const PosterCard({super.key, required this.item});

  final BangumiItem item;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: item.nameCn,
        child: GestureDetector(
          onTap: () => context.pushNamed('/info/', arguments: item),
          child: Container(
            foregroundDecoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppDesign.posterRadius),
              border: Border.all(color: const Color(0x2EFFFFFF), width: 0.5),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppDesign.posterRadius),
              child: LayoutBuilder(
                builder: (_, box) => Hero(
                  tag: item.id,
                  flightShuttleBuilder: NetworkImgLayer.heroFlightShuttleBuilder,
                  child: NetworkImgLayer(
                    src: item.images['large'] ?? '',
                    width: box.maxWidth,
                    height: box.maxHeight,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// A wide card with the show's art, title and how far through it you are.
class ContinueCard extends StatelessWidget {
  const ContinueCard({super.key, required this.history, required this.onTap});

  final History history;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = history.bangumiItem;
    final banner = item.images['banner'] ?? '';
    return SizedBox(
      width: 268,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetworkImgLayer(
              src: banner.isEmpty ? item.images['large'] : banner,
              width: 268,
              height: 168,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xD9000000)],
                  stops: [0.35, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TitleLogo(item: item, compact: true),
                  const SizedBox(height: 6),
                  Row(children: [
                    const SFIcon(SF.play,
                        size: 18, color: Colors.white),
                    const SizedBox(width: 4),
                    Text('Episode ${history.lastWatchEpisode}',
                        style: const TextStyle(
                            color: Color(0xCCFFFFFF), fontSize: 13)),
                  ]),
                ],
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}

/// Full-width artwork that fades into the black page, one title at a time.
class HeroCarousel extends StatefulWidget {
  const HeroCarousel({super.key, required this.items});

  final List<BangumiItem> items;

  @override
  State<HeroCarousel> createState() => _HeroCarouselState();
}

class _HeroCarouselState extends State<HeroCarousel> {
  final _pages = PageController();
  Timer? _timer;
  int _index = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  void _restart() {
    _timer?.cancel();
    if (MediaQuery.disableAnimationsOf(context) ||
        RouteVisibility.isCoveredOf(context)) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!_pages.hasClients) return;
      _pages.animateToPage(
        (_index + 1) % widget.items.length,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    return SizedBox(
      height: AppDesign.heroHeight(size.height),
      child: Stack(
        children: [
          PageView.builder(
            controller: _pages,
            itemCount: widget.items.length,
            onPageChanged: (index) {
              setState(() => _index = index);
              _restart();
            },
            itemBuilder: (_, index) => _HeroPage(item: widget.items[index]),
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 8,
            child: ExcludeSemantics(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 0; i < widget.items.length; i++)
                    AnimatedContainer(
                      duration: const Duration(milliseconds: 250),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: 6,
                      height: 6,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: i == _index
                            ? Colors.white
                            : const Color(0x59FFFFFF),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroPage extends StatelessWidget {
  const _HeroPage({required this.item});

  final BangumiItem item;

  @override
  Widget build(BuildContext context) {
    void open() => context.pushNamed('/info/', arguments: item);
    return GestureDetector(
      onTap: open,
      child: LayoutBuilder(
        builder: (context, box) {
          final wide = box.maxWidth > box.maxHeight * 1.2;
          final banner = item.images['banner'] ?? '';
          return Stack(
            fit: StackFit.expand,
            children: [
              ArtworkFade(
                child: NetworkImgLayer(
                  src:
                      wide && banner.isNotEmpty ? banner : item.images['large'],
                  width: box.maxWidth,
                  height: box.maxHeight,
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TitleLogo(item: item),
                    if (item.metaTags.isNotEmpty) ...[
                      const SizedBox(height: 8),
                      Text(item.metaTags.take(3).join('  ·  '),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Color(0xB3FFFFFF), fontSize: 14)),
                    ],
                    const SizedBox(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        PlayPill(onPressed: open),
                        const SizedBox(width: 12),
                        CollectButton.glass(bangumiItem: item, size: 50),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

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
