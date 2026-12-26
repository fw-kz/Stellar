import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/poster_tile.dart';
import 'package:kazumi/bean/widget/empty_state_widget.dart';
import 'package:kazumi/bean/widget/error_widget.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/large_title_page.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';
import 'package:kazumi/pages/popular/popular_page.dart' show GenrePill;
import 'package:kazumi/request/apis/anilist_api.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/utils/theme.dart';

class CategoryArgs {
  const CategoryArgs({required this.row, required this.kind});

  final DiscoverRow row;
  final DiscoverKind kind;
}

/// A whole category as a page of posters, narrowed with the genre buttons.
class CategoryPage extends StatefulWidget {
  const CategoryPage({super.key, required this.args});

  final CategoryArgs args;

  @override
  State<CategoryPage> createState() => _CategoryPageState();
}

class _CategoryPageState extends State<CategoryPage> {
  static const _pageSize = 30;

  DiscoverRow get _row => widget.args.row;

  /// Narrows the list; a genre's own page picks a second one.
  String? _genre;
  final List<BangumiItem> _items = [];
  int _page = 0;
  bool _loading = false;
  bool _finished = false;
  bool _failed = false;

  /// Grows with every new choice so late answers to an old one are dropped.
  int _request = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  ShowQuery get _query {
    final genre = _genre;
    final query = _row.query;
    if (genre == null) return query;
    final isGenre = AniListApi.genreNames.contains(genre);
    return query.copyWith(
      genres: isGenre ? [genre] : null,
      tags: isGenre ? null : [genre],
    );
  }

  Future<void> _load() async {
    if (_loading || _finished) return;
    final request = _request;
    setState(() {
      _loading = true;
      _failed = false;
    });
    try {
      final next =
          (await AniListApi.pages([_query], page: _page + 1, perPage: _pageSize))
              .single;
      if (!mounted || request != _request) return;
      final own = _row.genre;
      final known = {for (final item in _items) item.id};
      setState(() {
        _page++;
        _finished = next.length < _pageSize;
        // AniList matches either genre, and both are wanted here.
        _items.addAll(next.where((item) =>
            known.add(item.id) &&
            (_genre == null || own == null || _hasGenre(item, own))));
        _loading = false;
      });
      if (_items.length < 12 && !_finished && _page < 5) await _load();
    } catch (e) {
      KazumiLogger().w('Category: page failed', error: e);
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _failed = true;
      });
    }
  }

  bool _hasGenre(BangumiItem item, String genre) =>
      !AniListApi.genreNames.contains(genre) || item.metaTags.contains(genre);

  void _select(String? genre) {
    if (genre == _genre) return;
    setState(() {
      _request++;
      _genre = genre;
      _items.clear();
      _page = 0;
      _finished = false;
      _loading = false;
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    final width = MediaQuery.sizeOf(context).width -
        safe.horizontal -
        AppDesign.pageInset * 2;
    return NotificationListener<ScrollUpdateNotification>(
      onNotification: (notification) {
        if (notification.metrics.axis == Axis.vertical &&
            notification.metrics.extentAfter < 900 &&
            !_failed) {
          _load();
        }
        return false;
      },
      child: LargeTitlePage(
        title: _row.title,
        leading: GlassIconButton.back(() => context.maybePop()),
        slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: 38,
              child: ListView(
                scrollDirection: Axis.horizontal,
                padding: AppDesign.rowInsets(context),
                children: [
                  GenrePill(
                    label: 'All',
                    selected: _genre == null,
                    onTap: () => _select(null),
                  ),
                  for (final genre in discoverGenres)
                    if (genre != _row.genre)
                      GenrePill(
                        label: genre,
                        selected: genre == _genre,
                        onTap: () => _select(genre),
                      ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: AppDesign.rowInsets(context, top: 18),
            sliver: SliverPosterGrid(items: _items, width: width),
          ),
          SliverToBoxAdapter(child: _footer()),
        ],
      ),
    );
  }

  Widget _footer() {
    if (_failed) {
      return GeneralErrorWidget(
        title: 'Couldn\'t load shows',
        errMsg: 'Check your internet connection and try again.',
        onRetry: _load,
      );
    }
    if (_loading) {
      return const Padding(
        padding: EdgeInsets.all(28),
        child: Center(
          child: SizedBox.square(
            dimension: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }
    if (_items.isEmpty) {
      return const GeneralEmptyState(
          icon: SF.searchNone, title: 'Nothing here yet');
    }
    return const SizedBox(height: 12);
  }
}
