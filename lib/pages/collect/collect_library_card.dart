part of 'collect_library_view.dart';

/// A row of the list: poster, name and a few facts, with a menu at the end.
class _CollectListTile extends StatelessWidget {
  const _CollectListTile({
    super.key,
    required this.entry,
    this.rating,
    required this.showStatus,
    required this.onOpen,
    required this.onChangeType,
  });

  final CollectedBangumi entry;
  final String? rating;

  /// Says which category the show is in.
  final bool showStatus;
  final VoidCallback onOpen;
  final ValueChanged<CollectType>? onChangeType;

  static const _posterWidth = 62.0;
  static const _gap = 14.0;
  static const titleStart = _posterWidth + _gap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final item = entry.bangumiItem;
    final title = CollectLibraryQuery.titleOf(entry);
    final airDate = DateTime.tryParse(item.airDate);
    final facts = [
      if (showStatus) CollectType.fromValue(entry.type).label,
      if (airDate != null) '${airDate.year}',
      ?rating,
    ];
    void open() => ZoomCard.open(context, onOpen);

    return Row(
      children: [
        Expanded(
          child: Semantics(
            button: true,
            label: [title, ...facts].join(', ').replaceFirst('★', 'rated'),
            excludeSemantics: true,
            onTap: open,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: open,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    SizedBox(
                      width: _posterWidth,
                      height: _posterWidth * 1.5,
                      child: ZoomCard(
                        radius: 8,
                        border: const Color(0x2EFFFFFF),
                        child: NetworkImgLayer(
                          src: item.images['large'] ??
                              item.images['common'] ??
                              '',
                          width: _posterWidth,
                          height: _posterWidth * 1.5,
                          borderRadius: BorderRadius.zero,
                        ),
                      ),
                    ),
                    const SizedBox(width: _gap),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            title,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.titleMedium,
                          ),
                          if (facts.isNotEmpty) ...[
                            const SizedBox(height: 4),
                            Text(
                              facts.join('  ·  '),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.onSurfaceVariant),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SizedBox.square(
          dimension: 44,
          child: _CollectEntryMenu(entry: entry, onChanged: onChangeType),
        ),
      ],
    );
  }
}

/// Moves a show to another category or takes it out.
class _CollectEntryMenu extends StatelessWidget {
  const _CollectEntryMenu({required this.entry, required this.onChanged});

  final CollectedBangumi entry;
  final ValueChanged<CollectType>? onChanged;

  @override
  Widget build(BuildContext context) {
    final type = CollectType.fromValue(entry.type);
    final title = CollectLibraryQuery.titleOf(entry);
    return GlassMenu(
      enabled: onChanged != null,
      entries: [
        for (final status in _collectCategories.nonNulls)
          GlassMenuEntry(
            label: status.label,
            symbol: status.symbol,
            selected: status == type,
            onPressed: () {
              if (status != type) onChanged?.call(status);
            },
          ),
        const GlassMenuEntry.divider(),
        GlassMenuEntry(
          label: 'Remove from library',
          symbol: 'trash',
          destructive: true,
          onPressed: () => onChanged?.call(CollectType.none),
        ),
      ],
      builder: (context, toggle) => IconButton(
        tooltip: 'Manage $title · ${type.label}',
        onPressed: toggle,
        padding: EdgeInsets.zero,
        style: IconButton.styleFrom(
          minimumSize: Size.zero,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        icon: SFIcon(
          SF.more,
          size: 19,
          color: Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }
}
