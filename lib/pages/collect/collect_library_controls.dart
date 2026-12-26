part of 'collect_library_view.dart';

/// The categories, as the same capsules Discover has.
class _CollectCategories extends StatefulWidget {
  const _CollectCategories({
    required this.selected,
    required this.count,
    required this.onSelected,
  });

  final CollectType? selected;
  final int Function(CollectType?) count;
  final ValueChanged<CollectType?> onSelected;

  @override
  State<_CollectCategories> createState() => _CollectCategoriesState();
}

class _CollectCategoriesState extends State<_CollectCategories> {
  final _pills = {for (final type in _collectCategories) type: GlobalKey()};

  @override
  void didUpdateWidget(covariant _CollectCategories oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selected == widget.selected) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final pill = _pills[widget.selected]?.currentContext;
      if (pill == null || !pill.mounted) return;
      final slider = Scrollable.of(pill).position;
      slider.ensureVisible(
        pill.findRenderObject()!,
        alignment: 0.5,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) => SizedBox(
        height: GenrePill.height,
        child: SingleChildScrollView(
          key: const PageStorageKey('collect-filter-strip'),
          scrollDirection: Axis.horizontal,
          padding: AppDesign.rowInsets(context),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final type in _collectCategories)
                GenrePill(
                  key: _pills[type],
                  label: type?.label ?? 'All',
                  semanticsLabel: '${type?.label ?? 'All'}, '
                      '${_titles(widget.count(type))}',
                  selected: type == widget.selected,
                  ink: Theme.of(context).colorScheme.onSurface,
                  onTap: () => widget.onSelected(type),
                ),
            ],
          ),
        ),
      );
}

String _titles(int count) => count == 1 ? '1 title' : '$count titles';

/// How many there are, under the last one.
class _TitleCount extends StatelessWidget {
  const _TitleCount(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 24),
        child: Text(
          _titles(count),
          textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(context).colorScheme.onSurfaceVariant),
        ),
      );
}

/// Layout, order and sync in one menu.
class _LibraryMenu extends StatelessWidget {
  const _LibraryMenu({
    required this.layout,
    required this.sort,
    required this.onLayout,
    required this.onSort,
    required this.onSync,
  });

  final CollectLayout layout;
  final CollectSort sort;
  final ValueChanged<CollectLayout> onLayout;
  final ValueChanged<CollectSort> onSort;
  final VoidCallback? onSync;

  @override
  Widget build(BuildContext context) => GlassMenuButton(
        icon: SF.more,
        symbol: 'ellipsis',
        label: 'Library options',
        entries: [
          for (final (value, label, symbol) in const [
            (CollectLayout.cards, 'Grid', 'square.grid.2x2'),
            (CollectLayout.list, 'List', 'list.bullet'),
          ])
            GlassMenuEntry(
              label: label,
              symbol: symbol,
              selected: value == layout,
              onPressed: () => onLayout(value),
            ),
          const GlassMenuEntry.divider(),
          for (final value in CollectSort.values)
            GlassMenuEntry(
              label: value.label,
              symbol: switch (value) {
                CollectSort.recentlyChanged => 'clock',
                CollectSort.title => 'textformat',
                CollectSort.rating => 'star',
                CollectSort.airDate => 'calendar',
              },
              selected: value == sort,
              onPressed: () => onSort(value),
            ),
          const GlassMenuEntry.divider(),
          GlassMenuEntry(
            label: 'Sync library',
            symbol: 'arrow.triangle.2.circlepath',
            onPressed: onSync,
          ),
        ],
      );
}

/// Opens under the title.
class _SearchField extends StatelessWidget {
  const _SearchField({
    required this.visible,
    required this.controller,
    required this.focusNode,
    required this.onChanged,
  });

  final bool visible;
  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grey = theme.colorScheme.onSurfaceVariant;
    return AnimatedSize(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: !visible
          ? const SizedBox(width: double.infinity)
          : Padding(
              padding: AppDesign.rowInsets(context, bottom: 16),
              child: TextField(
                controller: controller,
                focusNode: focusNode,
                textInputAction: TextInputAction.search,
                autocorrect: false,
                style: theme.textTheme.bodyLarge,
                decoration: InputDecoration(
                  hintText: 'Search your library',
                  hintStyle: theme.textTheme.bodyLarge?.copyWith(color: grey),
                  isDense: true,
                  filled: true,
                  fillColor: theme.colorScheme.surfaceContainerHigh,
                  contentPadding: const EdgeInsets.symmetric(vertical: 11),
                  prefixIcon: Padding(
                    padding: const EdgeInsetsDirectional.only(
                        start: 14, end: 8),
                    child: SFIcon(SF.search, size: 19, color: grey),
                  ),
                  prefixIconConstraints: const BoxConstraints(),
                  border: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                  focusedBorder: const OutlineInputBorder(
                    borderRadius: BorderRadius.all(Radius.circular(22)),
                    borderSide: BorderSide.none,
                  ),
                ),
                onChanged: onChanged,
                onTapOutside: (_) => focusNode.unfocus(),
              ),
            ),
    );
  }
}
