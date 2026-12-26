part of 'search_page.dart';

class _SearchHeading extends StatelessWidget {
  const _SearchHeading(this.text, {this.action, this.onAction});

  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: AppDesign.rowInsets(context, bottom: 12),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: theme.textTheme.headlineSmall),
            ),
          ),
          if (action case final action?)
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onAction,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 0, 4),
                  child: Text(
                    action,
                    style: theme.textTheme.bodyLarge
                        ?.copyWith(color: theme.colorScheme.primary),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The last searches. One is removed with a swipe to the left.
class _RecentSearches extends StatelessWidget {
  const _RecentSearches({
    required this.searches,
    required this.onOpen,
    required this.onDelete,
    required this.onClear,
  });

  final List<SearchHistory> searches;
  final ValueChanged<SearchHistory> onOpen;
  final ValueChanged<SearchHistory> onDelete;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 26),
        child: Column(
          children: [
            _SearchHeading('Recent', action: 'Clear', onAction: onClear),
            for (final (i, search) in searches.indexed) ...[
              if (i > 0)
                Divider(
                  height: 0.5,
                  thickness: 0.5,
                  indent: AppDesign.pageInset + 34,
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              _RecentSearch(
                key: ValueKey(search.key),
                label: _readableQuery(search.keyword),
                onOpen: () => onOpen(search),
                onDelete: () => onDelete(search),
              ),
            ],
          ],
        ),
      );
}

class _RecentSearch extends StatelessWidget {
  const _RecentSearch({
    super.key,
    required this.label,
    required this.onOpen,
    required this.onDelete,
  });

  final String label;
  final VoidCallback onOpen;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Semantics(
      customSemanticsActions: {
        const CustomSemanticsAction(label: 'Delete'): onDelete,
      },
      child: Dismissible(
        key: ValueKey(label),
        direction: DismissDirection.endToStart,
        onDismissed: (_) => onDelete(),
        background: Container(
          color: const Color(0xFFFF453A),
          alignment: Alignment.centerRight,
          padding: const EdgeInsets.only(right: 24),
          child: const SFIcon(SF.trash, size: 22, color: Colors.white),
        ),
        child: Material(
          color: theme.scaffoldBackgroundColor,
          child: InkWell(
            onTap: onOpen,
            child: Padding(
              padding: AppDesign.rowInsets(context, top: 12, bottom: 12),
              child: Row(
                children: [
                  SFIcon(
                    SF.clock,
                    size: 20,
                    color: theme.colorScheme.onSurfaceVariant,
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GenreGrid extends StatelessWidget {
  const _GenreGrid({required this.art, required this.onOpen});

  final BrowseArt art;
  final ValueChanged<String> onOpen;

  static const _gap = AppDesign.posterSpacing;

  @override
  Widget build(BuildContext context) => SliverLayoutBuilder(
        builder: (context, room) {
          final width = room.crossAxisExtent;
          final columns = ((width + _gap) / (240 + _gap)).ceil().clamp(2, 6);
          final tile = Size((width - _gap * (columns - 1)) / columns, 104);
          return ListenableBuilder(
            listenable: art,
            builder: (context, _) => SliverGrid.builder(
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: columns,
                crossAxisSpacing: _gap,
                mainAxisSpacing: _gap,
                mainAxisExtent: tile.height,
              ),
              itemCount: discoverGenres.length,
              itemBuilder: (_, i) => _GenreTile(
                genre: discoverGenres[i],
                hue: 360 * i / discoverGenres.length,
                size: tile,
                cover: art[discoverGenres[i]],
                onPressed: () => onOpen(discoverGenres[i]),
              ),
            ),
          );
        },
      );
}

/// A genre over the cover of one of its best-known shows.
class _GenreTile extends StatefulWidget {
  const _GenreTile({
    required this.genre,
    required this.hue,
    required this.size,
    required this.cover,
    required this.onPressed,
  });

  final String genre;

  /// The colour it has without a picture.
  final double hue;
  final Size size;
  final ShowCover? cover;
  final VoidCallback onPressed;

  @override
  State<_GenreTile> createState() => _GenreTileState();
}

class _GenreTileState extends State<_GenreTile> {
  bool _pressed = false;

  void _press(bool pressed) {
    if (mounted && _pressed != pressed) setState(() => _pressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    final cover = widget.cover;
    final glow = ShowPalette.parse(cover?.color)?.glow ??
        HSLColor.fromAHSL(1, widget.hue, 0.42, 0.34).toColor();
    final width = widget.size.width;
    // Covers are taller than they are wide, and the faces are near the top.
    final height = width * 1.42;
    return Semantics(
      button: true,
      label: widget.genre,
      excludeSemantics: true,
      onTap: widget.onPressed,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onPressed,
        onTapDown: (_) => _press(true),
        onTapUp: (_) => _press(false),
        onTapCancel: () => _press(false),
        child: AnimatedScale(
          scale: _pressed && !MediaQuery.disableAnimationsOf(context) ? 0.96 : 1,
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOut,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              fit: StackFit.expand,
              children: [
                AnimatedContainer(
                  duration: const Duration(milliseconds: 300),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Color.lerp(glow, Colors.white, 0.14)!,
                        Color.lerp(glow, Colors.black, 0.24)!,
                      ],
                    ),
                  ),
                ),
                if (cover != null)
                  Positioned(
                    left: 0,
                    right: 0,
                    top: -(height - widget.size.height) * 0.26,
                    height: height,
                    child: NetworkImgLayer(
                      src: cover.url,
                      width: width,
                      height: height,
                      borderRadius: BorderRadius.zero,
                      placeholder: const SizedBox.shrink(),
                    ),
                  ),
                const DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [Color(0x14000000), Color(0xB8000000)],
                      stops: [0.3, 1],
                    ),
                  ),
                ),
                Positioned(
                  left: 14,
                  right: 14,
                  bottom: 11,
                  child: Text(
                    widget.genre,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context)
                        .textTheme
                        .titleMedium
                        ?.copyWith(color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
