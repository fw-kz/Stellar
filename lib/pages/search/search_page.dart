import 'dart:async';

import 'package:flutter/cupertino.dart' show CupertinoSwitch;
import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart' show CustomSemanticsAction;
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/card/poster_tile.dart';
import 'package:kazumi/bean/widget/empty_state_widget.dart';
import 'package:kazumi/bean/widget/error_widget.dart';
import 'package:kazumi/bean/widget/genre_pill.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/glass_menu_button.dart';
import 'package:kazumi/bean/widget/large_title_page.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/bean/widget/pane.dart';
import 'package:kazumi/bean/widget/search_field.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/search/search_history_module.dart';
import 'package:kazumi/pages/popular/category_page.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';
import 'package:kazumi/pages/search/browse_art.dart';
import 'package:kazumi/pages/search/search_controller.dart';
import 'package:kazumi/request/apis/anilist_api.dart' show ShowCover;
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/date_time.dart';
import 'package:kazumi/utils/search_parser.dart';
import 'package:kazumi/utils/show_palette.dart';
import 'package:kazumi/utils/theme.dart';

part 'search_browse.dart';
part 'search_filter_sheet.dart';
part 'search_widgets.dart';

/// Search: the last searches and the genres to begin with, and posters as soon
/// as something is typed or chosen.
class SearchPage extends StatefulWidget {
  const SearchPage({
    super.key,
    required this.controller,
    required this.art,
    this.initialQuery = '',
  });

  final SearchPageController controller;
  final BrowseArt art;
  final String initialQuery;

  @override
  State<SearchPage> createState() => _SearchPageState();
}

class _SearchPageState extends State<SearchPage>
    with SingleTickerProviderStateMixin {
  /// How long typing has to rest before the search follows.
  static const _pause = Duration(milliseconds: 450);

  final _input = TextEditingController();
  final _inputFocus = FocusNode();
  final _scroll = ScrollController();
  Timer? _typing;

  /// Fades between what there is to begin with and what was found.
  late final _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  late final _fade = CurvedAnimation(parent: _change, curve: Curves.easeOut);

  /// Everything about the search but its words.
  SearchFilterState _filters = const SearchFilterState();

  /// What is listed, or null before anything was looked for.
  String? _query;

  SearchPageController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_loadMoreOnScroll);
    _controller.loadSearchHistories();
    widget.art.load();
    if (widget.initialQuery.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFor(widget.initialQuery);
      });
    }
  }

  @override
  void dispose() {
    _typing?.cancel();
    _fade.dispose();
    _change.dispose();
    _input.dispose();
    _inputFocus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  /// Lists what [state] describes. Only searches made on purpose are [kept]
  /// among the recent ones, not every pause in typing or change of filters.
  Future<void> _search(SearchFilterState state, {bool kept = true}) async {
    _typing?.cancel();
    final query = SearchParser.fromFilterState(state);
    final first = _query == null;
    if (query == _query && !_controller.isTimeOut) {
      if (kept) await _controller.remember(query);
      return;
    }
    if (kept && _input.text != state.keyword) {
      _input.value = TextEditingValue(
        text: state.keyword,
        selection: TextSelection.collapsed(offset: state.keyword.length),
      );
    }
    setState(() {
      _filters = state.copyWith(keyword: '');
      _query = query;
    });
    _startOver(fade: first);
    await _controller.searchBangumi(query, type: 'init', keep: kept);
  }

  Future<void> _searchFor(String query) {
    _inputFocus.unfocus();
    return _search(SearchParser(query).toFilterState());
  }

  /// Filters can be typed as well, as in `tag:Music`.
  void _onSubmitted(String text) {
    _inputFocus.unfocus();
    final typed = SearchParser(text).toFilterState();
    _search(_isPlain(typed)
        ? _filters.copyWith(id: '', keyword: typed.keyword)
        : typed);
  }

  void _onTyped(String text) {
    _typing?.cancel();
    final typed = SearchParser(text).toFilterState();
    if (!_isPlain(typed)) return;
    final state = _filters.copyWith(id: '', keyword: typed.keyword);
    if (_isBlank(state)) {
      _showBeginning();
    } else {
      _typing = Timer(_pause, () => _search(state, kept: false));
    }
  }

  /// Whether it is nothing but words.
  static bool _isPlain(SearchFilterState state) =>
      !state.isIdSearch && !state.hasAdvancedFilters;

  /// Whether it says nothing about what to look for.
  static bool _isBlank(SearchFilterState state) =>
      state.keyword.isEmpty &&
      !state.isIdSearch &&
      _filterLabels(state).isEmpty;

  /// Searches again with the same words.
  void _refine(SearchFilterState rest) {
    final state = rest.copyWith(keyword: _input.text.trim());
    if (_isBlank(state)) {
      _showBeginning();
    } else {
      _search(state, kept: false);
    }
  }

  void _showBeginning() {
    if (_query == null) return;
    setState(() {
      _filters = const SearchFilterState();
      _query = null;
    });
    _controller.clearResults();
    _startOver(fade: true);
  }

  void _startOver({required bool fade}) {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (fade && !MediaQuery.disableAnimationsOf(context)) {
      _change.forward(from: 0);
    }
  }

  void _loadMoreOnScroll() {
    final query = _query;
    if (query == null ||
        !_scroll.hasClients ||
        _scroll.position.extentAfter > 900 ||
        _controller.isTimeOut) {
      return;
    }
    _controller.searchBangumi(query);
  }

  Future<void> _chooseFilters() async {
    _inputFocus.unfocus();
    final before = _SearchFilters(
      state: _filters.copyWith(keyword: _input.text.trim()),
      hideWatched: _controller.notShowWatchedBangumis,
      hideDropped: _controller.notShowAbandonedBangumis,
    );
    final chosen = await _showFilterSheet(context, before);
    if (!mounted) return;
    await _controller.setNotShowWatchedBangumis(chosen.hideWatched);
    await _controller.setNotShowAbandonedBangumis(chosen.hideDropped);
    if (!mounted || chosen.sameSearch(before)) return;
    _refine(chosen.state);
  }

  Future<void> _imageSearch() async {
    _inputFocus.unfocus();
    final result = await context.pushNamed('/search/image');
    if (mounted && result is String && result.isNotEmpty) {
      await _searchFor(result);
    }
  }

  void _openGenre(String genre) => context.pushNamed(
        '/discover/category',
        arguments: CategoryArgs(
          row: DiscoverRow.genre(genre, DiscoverKind.all),
          kind: DiscoverKind.all,
        ),
      );

  /// A search that led somewhere is worth keeping.
  void _open(BangumiItem item) {
    if (_query case final query?) _controller.remember(query);
    context.pushNamed('/info/', arguments: item);
  }

  @override
  Widget build(BuildContext context) => PullToClose(
        child: Observer(
          builder: (context) => LargeTitlePage(
            title: 'Search',
            controller: _scroll,
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            leading: GlassIconButton.back(() => context.maybePop()),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (_query != null && !_filters.isIdSearch) ...[
                  _SortMenu(
                    value: _filters.sort,
                    onChanged: (sort) => _refine(_filters.copyWith(sort: sort)),
                  ),
                  const SizedBox(width: 10),
                ],
                GlassIconButton(
                  icon: SF.sliders,
                  symbol: 'slider.horizontal.3',
                  label: 'Filters',
                  onPressed: _chooseFilters,
                ),
                const SizedBox(width: 4),
              ],
            ),
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: AppDesign.rowInsets(context, bottom: 20),
                  child: SearchField(
                    controller: _input,
                    focusNode: _inputFocus,
                    hint: 'Shows and films',
                    busy: _controller.isLoading &&
                        _controller.bangumiList.isNotEmpty,
                    trailing: SearchFieldButton(
                      icon: SF.imageSearch,
                      label: 'Search with a picture',
                      onPressed: _imageSearch,
                    ),
                    onChanged: _onTyped,
                    onSubmitted: _onSubmitted,
                  ),
                ),
              ),
              if (_query == null) ..._beginning() else ..._results(),
            ],
          ),
        ),
      );

  List<Widget> _beginning() {
    final recent = _controller.searchHistories.take(5).toList();
    return [
      if (recent.isNotEmpty)
        SliverToBoxAdapter(
          child: FadeTransition(
            opacity: _fade,
            child: _RecentSearches(
              searches: recent,
              onOpen: (search) => _searchFor(search.keyword),
              onDelete: _controller.deleteSearchHistory,
              onClear: _controller.clearSearchHistory,
            ),
          ),
        ),
      SliverToBoxAdapter(
        child: FadeTransition(
            opacity: _fade, child: const _SearchHeading('Browse')),
      ),
      SliverFadeTransition(
        opacity: _fade,
        sliver: SliverPadding(
          padding: AppDesign.rowInsets(context),
          sliver: _GenreGrid(art: widget.art, onOpen: _openGenre),
        ),
      ),
    ];
  }

  List<Widget> _results() {
    final found = _controller.bangumiList;
    final hidden = {
      if (_controller.notShowWatchedBangumis)
        ..._controller.loadWatchedBangumiIds(),
      if (_controller.notShowAbandonedBangumis)
        ..._controller.loadAbandonedBangumiIds(),
    };
    final items = [
      for (final item in found)
        if (!hidden.contains(item.id)) item,
    ];
    final showRating = GStorage.getSetting(SettingsKeys.showRating);
    return [
      if (_filters.isIdSearch || _filterLabels(_filters).isNotEmpty)
        SliverToBoxAdapter(
          child: _ChosenFilters(state: _filters, onChanged: _refine),
        ),
      if (items.isEmpty)
        SliverFillRemaining(
          hasScrollBody: false,
          child: FadeTransition(
            opacity: _fade,
            child: _nothing(found.length),
          ),
        )
      else ...[
        SliverFadeTransition(
          opacity: _fade,
          sliver: SliverPadding(
            padding: AppDesign.rowInsets(context),
            sliver: SliverLayoutBuilder(
              builder: (context, room) => SliverPosterGrid(
                items: items,
                width: room.crossAxisExtent,
                onOpen: _open,
                badges: [
                  for (final item in items)
                    showRating && item.ratingScore > 0
                        ? '★ ${item.ratingScore.toStringAsFixed(1)}'
                        : null,
                ],
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: _SearchFooter(
            count: items.length,
            hidden: found.length - items.length,
            more: _controller.hasMoreSearchResults,
            failed: _controller.isTimeOut,
            onRetry: () => _controller.searchBangumi(_query!),
          ),
        ),
      ],
    ];
  }

  /// In place of the posters when there are none.
  Widget _nothing(int found) {
    if (_controller.isLoading) return const Center(child: _SearchSpinner());
    if (_controller.isTimeOut) {
      return GeneralErrorWidget(
        title: 'Couldn\'t search',
        errMsg: 'Check your internet connection and try again.',
        onRetry: () => _controller.searchBangumi(_query!, type: 'init'),
      );
    }
    if (found > 0) {
      return GeneralEmptyState(
        icon: SF.filterOff,
        title: 'Your filters hide them all',
        message: 'These are all shows you\'ve watched or dropped.',
        actions: [
          StateActionButton.tonal(
            onPressed: () async {
              await _controller.setNotShowWatchedBangumis(false);
              await _controller.setNotShowAbandonedBangumis(false);
            },
            icon: SF.eye,
            text: 'Show them',
          ),
        ],
      );
    }
    return const GeneralEmptyState(
      icon: SF.search,
      title: 'No results',
      message: 'Check the spelling or try another title.',
    );
  }
}
