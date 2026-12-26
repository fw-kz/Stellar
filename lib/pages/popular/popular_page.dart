import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/continue_card.dart';
import 'package:kazumi/bean/card/poster_tile.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/bean/widget/error_widget.dart';
import 'package:kazumi/bean/widget/star_logo.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/history/history_module.dart';
import 'package:kazumi/pages/history/history_controller.dart';
import 'package:kazumi/pages/menu/route_visibility.dart';
import 'package:kazumi/pages/popular/category_page.dart';
import 'package:kazumi/pages/popular/category_sheet.dart';
import 'package:kazumi/pages/popular/discover_controller.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';
import 'package:kazumi/pages/popular/episode_news.dart';
import 'package:kazumi/pages/popular/featured_card.dart';
import 'package:kazumi/services/player/history_playback_service.dart';
import 'package:kazumi/services/plugin/rule_engine_models.dart'
    show RuleCancelToken;
import 'package:kazumi/utils/show_palette.dart';
import 'package:kazumi/utils/theme.dart';

/// Discover: a featured card, Continue Watching, then sideways rows.
class PopularPage extends StatefulWidget {
  const PopularPage({
    super.key,
    required this.controller,
    required this.historyController,
    required this.playbackService,
    required this.news,
  });

  final DiscoverController controller;
  final HistoryController historyController;
  final HistoryPlaybackService playbackService;
  final EpisodeNews news;

  @override
  State<PopularPage> createState() => _PopularPageState();
}

class _PopularPageState extends State<PopularPage> with KazumiDialogOwner {
  late final ScrollController _scroll;
  final _scrolled = ValueNotifier<double>(0);
  final _glow = ValueNotifier<Color>(ShowPalette.neutral.glow);
  DiscoverController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scroll = ScrollController(initialScrollOffset: _controller.scrollOffset)
      ..addListener(_onScroll);
    _scrolled.value = _controller.scrollOffset;
    _controller.ensure(_controller.rows.first);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Coming back from the player: show the newest progress.
    if (!RouteVisibility.isCoveredOf(context)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        widget.historyController.init();
        _controller
          ..refreshIfOld()
          ..recommend([
            for (final history in widget.historyController.histories)
              history.bangumiItem.id,
          ]);
        widget.news.refresh();
      });
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _scrolled.dispose();
    _glow.dispose();
    super.dispose();
  }

  void _onScroll() {
    _controller.scrollOffset = _scroll.offset;
    _scrolled.value = _scroll.offset;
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

  /// Carries on where a started show was left, or opens its page.
  void _play(BangumiItem item) {
    final started = widget.historyController.histories
        .where((history) => history.bangumiItem.id == item.id)
        .firstOrNull;
    if (started != null) {
      _resume(started);
    } else {
      context.pushNamed('/info/', arguments: item);
    }
  }

  Future<void> _pickCategory() async {
    final genre = await showCategorySheet(context);
    if (genre == null || !mounted) return;
    _openRow(DiscoverRow.genre(genre, _controller.kind));
  }

  void _openRow(DiscoverRow row) => context.pushNamed('/discover/category',
      arguments: CategoryArgs(row: row, kind: _controller.kind));

  void _select(DiscoverKind kind) {
    _controller.select(kind);
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final safeTop = media.viewPadding.top;
    return Scaffold(
      body: ListenableBuilder(
        listenable: _controller,
        builder: (context, _) {
          final rows = _controller.rows;
          final featured = _controller.featured;
          final cardWidth = math.min(media.size.width - 32, 520.0);
          final cardHeight =
              math.min(cardWidth * 1.3, math.max(300.0, media.size.height * 0.62));
          final page = CustomScrollView(
            controller: _scroll,
            physics: const AlwaysScrollableScrollPhysics(
                parent: BouncingScrollPhysics()),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.only(top: safeTop + 6),
                  child: Column(
                    children: [
                      _TopBar(news: widget.news),
                      const SizedBox(height: 8),
                      _Pills(
                        kind: _controller.kind,
                        onSelected: _select,
                        onCategories: _pickCategory,
                      ),
                      const SizedBox(height: 14),
                    ],
                  ),
                ),
              ),
              if (featured.isEmpty && _controller.failed)
                SliverToBoxAdapter(
                  child: SizedBox(
                    height: cardHeight,
                    child: GeneralErrorWidget(
                      title: 'Couldn\'t load shows',
                      errMsg: 'Check your internet connection and try again.',
                      onRetry: () => _controller.retry(rows.first),
                    ),
                  ),
                )
              else
                SliverToBoxAdapter(
                  child: Center(
                    child: SizedBox(
                      width: cardWidth,
                      height: cardHeight,
                      child: featured.isEmpty
                          ? const _Skeleton(radius: 26)
                          : FeaturedCard(
                              key: ValueKey(
                                  (_controller.kind, _controller.personal)),
                              items: featured,
                              label: _controller.personal
                                  ? 'Recommended for you'
                                  : 'Trending now',
                              onColour: (color) => _glow.value = color,
                              onPlay: _play,
                            ),
                    ),
                  ),
                ),
              SliverToBoxAdapter(
                child: Observer(builder: (context) {
                  final history =
                      widget.historyController.histories.take(12).toList();
                  if (history.isEmpty) return const SizedBox.shrink();
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const RowHeading('Continue Watching'),
                      SizedBox(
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
                    ],
                  );
                }),
              ),
              SliverList.builder(
                itemCount: rows.length,
                itemBuilder: (_, index) => _Row(
                  key: ObjectKey(rows[index]),
                  row: rows[index],
                  controller: _controller,
                  onOpen: () => _openRow(rows[index]),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(height: 28 + media.padding.bottom),
              ),
            ],
          );
          return Stack(
            fit: StackFit.expand,
            children: [
              // The card's colour, stretching with the page when pulled down.
              ValueListenableBuilder(
                valueListenable: _glow,
                builder: (context, glow, _) => _Glow(
                  color: glow,
                  scrolled: _scrolled,
                  // On a light page it ends with the card, before any headings.
                  height: safeTop +
                      108 +
                      cardHeight +
                      (Theme.of(context).brightness == Brightness.dark
                          ? 300
                          : 0),
                ),
              ),
              Positioned.fill(
                child: ValueListenableBuilder(
                  valueListenable: _scrolled,
                  builder: (context, offset, child) => EdgeBlur(
                    top: safeTop + 26,
                    topOpacity: AlwaysStoppedAnimation(
                        (offset / 40).clamp(0.0, 1.0).toDouble()),
                    color: Color.lerp(
                      Color.lerp(_glow.value, Colors.black, 0.35),
                      Theme.of(context).scaffoldBackgroundColor,
                      (offset / (cardHeight + 200)).clamp(0.0, 1.0),
                    ),
                    child: child!,
                  ),
                  child: page,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Glow extends StatelessWidget {
  const _Glow({
    required this.color,
    required this.scrolled,
    required this.height,
  });

  final Color color;
  final ValueNotifier<double> scrolled;
  final double height;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: scrolled,
        builder: (context, offset, _) {
          if (offset > height) return const SizedBox.shrink();
          return Positioned(
            top: -math.max(0.0, offset),
            left: 0,
            right: 0,
            height: height + math.max(0.0, -offset),
            child: TweenAnimationBuilder(
              tween: ColorTween(end: color),
              duration: MediaQuery.disableAnimationsOf(context)
                  ? Duration.zero
                  : const Duration(milliseconds: 600),
              builder: (_, color, _) => DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      color!,
                      Color.lerp(color, Colors.black, 0.3)!,
                      Color.lerp(color, Colors.black, 0.6)!,
                      color.withValues(alpha: 0),
                    ],
                    stops: const [0, 0.35, 0.7, 1],
                  ),
                ),
              ),
            ),
          );
        },
      );
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.news});

  final EpisodeNews news;

  @override
  Widget build(BuildContext context) => Padding(
        padding: AppDesign.rowInsets(context).copyWith(right: 10),
        child: Row(
          children: [
            const StarLogo(size: 42),
            const Spacer(),
            IconButton(
              tooltip: 'Downloads',
              onPressed: () => context.pushNamed('/settings/download/'),
              icon: const SFIcon(SF.download, size: 27, color: Colors.white),
            ),
            ListenableBuilder(
              listenable: news,
              builder: (context, _) => IconButton(
                tooltip: news.hasNew ? 'New episodes' : 'Episode news',
                onPressed: () => context.pushNamed('/discover/news'),
                icon: Badge(
                  isLabelVisible: news.hasNew,
                  smallSize: 9,
                  backgroundColor: const Color(0xFFFF453A),
                  child:
                      const SFIcon(SF.bell, size: 27, color: Colors.white),
                ),
              ),
            ),
          ],
        ),
      );
}

class _Pills extends StatelessWidget {
  const _Pills({
    required this.kind,
    required this.onSelected,
    required this.onCategories,
  });

  final DiscoverKind kind;
  final ValueChanged<DiscoverKind> onSelected;
  final VoidCallback onCategories;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 38,
        child: ListView(
          scrollDirection: Axis.horizontal,
          padding: AppDesign.rowInsets(context),
          children: [
            for (final (label, value) in const [
              ('Series', DiscoverKind.series),
              ('Films', DiscoverKind.films),
              ('New & Hot', DiscoverKind.fresh),
            ])
              GenrePill(
                label: label,
                selected: value == kind,
                onTap: () => onSelected(value),
              ),
            GenrePill(
              label: 'Categories',
              icon: SF.chevronDown,
              selected: false,
              onTap: onCategories,
            ),
          ],
        ),
      );
}

/// A see-through capsule button.
class GenrePill extends StatelessWidget {
  const GenrePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 9),
        child: Semantics(
          button: true,
          selected: selected,
          child: Material(
            color: selected ? const Color(0x73FFFFFF) : const Color(0x1FFFFFFF),
            shape: const StadiumBorder(
                side: BorderSide(color: Color(0x38FFFFFF), width: 0.7)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: Colors.white),
                    ),
                    if (icon != null) ...[
                      const SizedBox(width: 5),
                      SFIcon(icon, size: 15, color: Colors.white),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}

/// A row's name; with [onTap] it leads to the full list.
class RowHeading extends StatelessWidget {
  const RowHeading(this.title, {super.key, this.onTap});

  final String title;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        header: true,
        button: onTap != null,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Padding(
            padding: AppDesign.rowInsets(context, top: 28, bottom: 12),
            child: Row(
              children: [
                Flexible(
                  child: Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.headlineSmall),
                ),
                if (onTap != null) ...[
                  const SizedBox(width: 6),
                  const SFIcon(SF.chevronRight,
                      size: 18, color: AppDesign.secondaryText),
                ],
              ],
            ),
          ),
        ),
      );
}

class _Row extends StatefulWidget {
  const _Row({
    super.key,
    required this.row,
    required this.controller,
    required this.onOpen,
  });

  final DiscoverRow row;
  final DiscoverController controller;
  final VoidCallback onOpen;

  @override
  State<_Row> createState() => _RowState();
}

class _RowState extends State<_Row> {
  static const _width = 122.0;

  @override
  void initState() {
    super.initState();
    widget.controller.ensure(widget.row);
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final shows = widget.controller.showsOf(row);
    final all = shows.items;
    if (all != null && all.isEmpty) return const SizedBox.shrink();
    final items = row.ranked ? all?.take(10).toList() : all;
    final height =
        PosterTile.heightFor(context, _width, showTitle: !row.ranked);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RowHeading(row.title, onTap: widget.onOpen),
        SizedBox(
          height: height,
          child: items == null && shows.failed
              ? Center(
                  child: TextButton.icon(
                    onPressed: () => widget.controller.retry(row),
                    icon: const SFIcon(SF.refresh, size: 18),
                    label: const Text('Try again'),
                  ),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  padding: AppDesign.rowInsets(context),
                  itemCount: items?.length ?? 6,
                  separatorBuilder: (_, _) => SizedBox(
                      width: row.ranked ? 4 : AppDesign.posterSpacing),
                  itemBuilder: (_, index) => items == null
                      ? const Align(
                          alignment: Alignment.topCenter,
                          child: SizedBox(
                            width: _width,
                            height: _width * 1.5,
                            child: _Skeleton(radius: AppDesign.posterRadius),
                          ),
                        )
                      : row.ranked
                          ? _RankedPoster(
                              place: index + 1,
                              item: items[index],
                              width: _width,
                            )
                          : PosterTile(item: items[index], width: _width),
                ),
        ),
      ],
    );
  }
}

/// A poster with its place in the chart tucked behind its left edge.
class _RankedPoster extends StatelessWidget {
  const _RankedPoster({
    required this.place,
    required this.item,
    required this.width,
  });

  final int place;
  final BangumiItem item;
  final double width;

  @override
  Widget build(BuildContext context) {
    final digits = place == 10 ? 106.0 : 62.0;
    TextStyle style(Paint paint) => TextStyle(
          fontFamily: AppleFont.display,
          fontSize: 148,
          height: 1,
          letterSpacing: -14,
          fontWeight: FontWeight.w900,
          foreground: paint,
        );
    return SizedBox(
      width: width + digits,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: 0,
            bottom: -10,
            child: ExcludeSemantics(
              child: MediaQuery.withNoTextScaling(
                child: Stack(
                  children: [
                    Text(
                      '$place',
                      style: style(Paint()
                        ..style = PaintingStyle.stroke
                        ..strokeWidth = 5
                        ..strokeJoin = StrokeJoin.round
                        ..color = const Color(0xFF8E8E93)),
                    ),
                    Text('$place',
                        style: style(Paint()..color = const Color(0xFF0B0B0C))),
                  ],
                ),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            child: Semantics(
              label: 'Number $place',
              child: PosterTile(item: item, width: width, showTitle: false),
            ),
          ),
        ],
      ),
    );
  }
}

class _Skeleton extends StatelessWidget {
  const _Skeleton({required this.radius});

  final double radius;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0x14FFFFFF),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: const SizedBox.expand(),
      );
}
