import 'package:flutter/material.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/card/poster_tile.dart';
import 'package:kazumi/bean/widget/collect_button.dart';
import 'package:kazumi/bean/widget/empty_state_widget.dart';
import 'package:kazumi/bean/widget/genre_pill.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/glass_menu_button.dart';
import 'package:kazumi/bean/widget/large_title_page.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/bean/widget/search_field.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/collect/collect_layout.dart';
import 'package:kazumi/modules/collect/collect_module.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/pages/collect/collect_library_query.dart';
import 'package:kazumi/utils/theme.dart';

part 'collect_library_card.dart';
part 'collect_library_controls.dart';

const _collectCategories = <CollectType?>[
  null,
  CollectType.watching,
  CollectType.planToWatch,
  CollectType.watched,
  CollectType.onHold,
  CollectType.abandoned,
];

/// The Library tab: the shows you keep, filtered by a row of capsules, as
/// posters or as a list.
class CollectLibraryView extends StatefulWidget {
  const CollectLibraryView({
    super.key,
    required this.entries,
    required this.ratingOf,
    required this.onOpen,
    required this.onChangeType,
    required this.canEdit,
    required this.layout,
    required this.onLayoutChanged,
    required this.onSync,
  });

  final List<CollectedBangumi> entries;

  /// Null for a show without a rating, or when ratings are off.
  final String? Function(BangumiItem) ratingOf;
  final ValueChanged<BangumiItem> onOpen;
  final void Function(BangumiItem, CollectType) onChangeType;
  final bool Function(BangumiItem) canEdit;
  final CollectLayout layout;
  final ValueChanged<CollectLayout> onLayoutChanged;

  /// Null while a sync is under way.
  final VoidCallback? onSync;

  @override
  State<CollectLibraryView> createState() => _CollectLibraryViewState();
}

class _CollectLibraryViewState extends State<CollectLibraryView>
    with SingleTickerProviderStateMixin {
  final _scroll = ScrollController();
  final _search = TextEditingController();
  final _searchFocus = FocusNode();

  /// Fades new results in.
  late final _change = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    value: 1,
  );
  late final _fade = CurvedAnimation(parent: _change, curve: Curves.easeOut);

  /// Null for all of them.
  CollectType? _type;
  CollectSort _sort = CollectSort.recentlyChanged;
  String _query = '';
  bool _searching = false;

  @override
  void dispose() {
    _fade.dispose();
    _change.dispose();
    _scroll.dispose();
    _search.dispose();
    _searchFocus.dispose();
    super.dispose();
  }

  /// Applies [change] to what is listed and starts again from the top.
  void _show(VoidCallback change, {bool fade = true}) {
    setState(change);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    if (fade && !MediaQuery.disableAnimationsOf(context)) {
      _change.forward(from: 0);
    }
  }

  void _select(CollectType? type) {
    if (type != _type) _show(() => _type = type);
  }

  /// A swipe across the page moves to the category beside this one.
  void _onSwipe(DragEndDetails details) {
    final speed = details.primaryVelocity ?? 0;
    if (speed.abs() < 300) return;
    final index = _collectCategories.indexOf(_type) + (speed < 0 ? 1 : -1);
    if (index < 0 || index >= _collectCategories.length) return;
    _select(_collectCategories[index]);
  }

  void _toggleSearch() {
    if (_searching) {
      _searchFocus.unfocus();
      _search.clear();
      _show(() {
        _searching = false;
        _query = '';
      }, fade: _query.isNotEmpty);
    } else {
      _show(() => _searching = true, fade: false);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _searchFocus.requestFocus();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final query = CollectLibraryQuery(widget.entries, _query);
    final entries = query.results(_type, _sort);
    final insets = AppDesign.rowInsets(context);
    return GestureDetector(
      onHorizontalDragEnd: _onSwipe,
      child: LargeTitlePage(
        title: 'Library',
        controller: _scroll,
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GlassIconButton(
              icon: _searching ? SF.close : SF.search,
              symbol: _searching ? 'xmark' : 'magnifyingglass',
              label: _searching ? 'Close search' : 'Search library',
              onPressed: _toggleSearch,
            ),
            const SizedBox(width: 10),
            _LibraryMenu(
              layout: widget.layout,
              sort: _sort,
              onLayout: (layout) =>
                  _show(() => widget.onLayoutChanged(layout)),
              onSort: (sort) => _show(() => _sort = sort),
              onSync: widget.onSync,
            ),
            const SizedBox(width: 4),
          ],
        ),
        slivers: [
          SliverToBoxAdapter(
            child: _LibrarySearch(
              visible: _searching,
              controller: _search,
              focusNode: _searchFocus,
              onChanged: (value) => _show(() => _query = value, fade: false),
            ),
          ),
          SliverToBoxAdapter(
            child: _CollectCategories(
              selected: _type,
              count: query.count,
              onSelected: _select,
            ),
          ),
          if (entries.isEmpty)
            SliverFillRemaining(
              hasScrollBody: false,
              child: FadeTransition(
                opacity: _fade,
                child: _emptyState(query.count(null)),
              ),
            )
          else ...[
            SliverFadeTransition(
              opacity: _fade,
              sliver: SliverPadding(
                padding: insets.copyWith(
                    top: widget.layout == CollectLayout.cards ? 18 : 8),
                sliver: SliverLayoutBuilder(
                  builder: (context, room) =>
                      widget.layout == CollectLayout.cards
                          ? _grid(entries, room.crossAxisExtent)
                          : _list(entries),
                ),
              ),
            ),
            SliverToBoxAdapter(child: _TitleCount(entries.length)),
          ],
        ],
      ),
    );
  }

  ValueChanged<CollectType>? _changeTypeFor(CollectedBangumi entry) =>
      widget.canEdit(entry.bangumiItem)
          ? (type) => widget.onChangeType(entry.bangumiItem, type)
          : null;

  Widget _list(List<CollectedBangumi> entries) => SliverList.separated(
        itemCount: entries.length,
        separatorBuilder: (_, _) => const Divider(
          height: 1,
          thickness: 0.5,
          indent: _CollectListTile.titleStart,
        ),
        itemBuilder: (_, index) => _CollectListTile(
          key: ValueKey('collect-${entries[index].bangumiItem.id}'),
          entry: entries[index],
          rating: widget.ratingOf(entries[index].bangumiItem),
          showStatus: _type == null,
          onOpen: () => widget.onOpen(entries[index].bangumiItem),
          onChangeType: _changeTypeFor(entries[index]),
        ),
      );

  Widget _grid(List<CollectedBangumi> entries, double width) =>
      SliverPosterGrid(
        items: [for (final entry in entries) entry.bangumiItem],
        badges: [
          for (final entry in entries)
            widget.ratingOf(entry.bangumiItem) ??
                (_type == null ? CollectType.fromValue(entry.type).label : null),
        ],
        width: width,
        onOpen: widget.onOpen,
        menuFor: (index) => _CollectEntryMenu(
          entry: entries[index],
          onChanged: _changeTypeFor(entries[index]),
        ),
      );

  Widget _emptyState(int matches) {
    if (_query.trim().isNotEmpty) {
      return GeneralEmptyState(
        icon: SF.search,
        title: 'No results',
        message: matches > 0
            ? 'It\'s in another category. Look under All.'
            : 'Check the spelling or try another title.',
      );
    }
    final (title, message) = matches == 0
        ? (
            'Your library is empty',
            'Tap the plus on a show to keep it here.',
          )
        : switch (_type) {
            CollectType.watching => (
                'Nothing you\'re watching',
                'Shows you mark as Watching appear here.',
              ),
            CollectType.planToWatch => (
                'Nothing planned yet',
                'Save a show for later and it appears here.',
              ),
            CollectType.watched => (
                'Nothing watched yet',
                'Shows you mark as Watched appear here.',
              ),
            CollectType.onHold => (
                'Nothing on hold',
                'Shows you put on hold appear here.',
              ),
            _ => ('Nothing dropped', 'Shows you drop appear here.'),
          };
    return GeneralEmptyState(
      icon: matches == 0 ? SF.libraryEmpty : SF.library,
      title: title,
      message: message,
    );
  }
}
