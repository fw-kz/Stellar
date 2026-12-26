part of 'search_page.dart';

/// AniList has no ranks to sort by, so an old search by rank goes by rating.
const _sorts = {
  'heat': ('Popularity', 'flame'),
  'score': ('Rating', 'star'),
  'match': ('Best match', 'text.magnifyingglass'),
};

const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

String _seasonLabel(String season) => switch (season.split('Q')) {
      [final year, '1'] => 'Winter $year',
      [final year, '2'] => 'Spring $year',
      [final year, '3'] => 'Summer $year',
      [final year, '4'] => 'Autumn $year',
      _ => season,
    };

String _dateLabel(SearchDateRange range) => '${range.start} to ${range.end}';

String _scoreLabel(SearchDoubleRange range) => switch (range) {
      SearchDoubleRange(min: final min?, max: null || 10) =>
        'Rated ${min.toStringAsFixed(1)} or more',
      _ => 'Rated ${range.toToken().replaceAll('..', ' to ')}',
    };

/// Each filter in [state], with what is left when it is taken away.
List<(String, SearchFilterState)> _filterLabels(SearchFilterState state) => [
      for (final tag in state.tags)
        (
          tag,
          state.copyWith(tags: [
            for (final other in state.tags)
              if (other != tag) other,
          ]),
        ),
      if (state.season.isNotEmpty)
        (_seasonLabel(state.season), state.copyWith(season: ''))
      else if (state.dateRange case final range?)
        (_dateLabel(range), state.copyWith(dateRange: null)),
      if (state.scoreRange case final range? when range.isValid)
        (_scoreLabel(range), state.copyWith(scoreRange: null)),
      if (state.weekdays.isNotEmpty)
        (
          [for (final day in state.weekdays) _weekdays[day - 1]].join(', '),
          state.copyWith(weekdays: const []),
        ),
    ];

String _readableQuery(String query) {
  final state = SearchParser(query).toFilterState();
  final parts = [
    if (state.keyword.isNotEmpty) state.keyword,
    if (state.id.isNotEmpty) 'Number ${state.id}',
    for (final (label, _) in _filterLabels(state)) label,
    if (state.sort != 'heat')
      if (_sorts[state.sort] case (final label, _)) 'By ${label.toLowerCase()}',
  ];
  return parts.isEmpty ? query : parts.join(' · ');
}

class _SortMenu extends StatelessWidget {
  const _SortMenu({required this.value, required this.onChanged});

  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) => GlassMenuButton(
        icon: SF.sort,
        symbol: 'arrow.up.arrow.down',
        label: 'Sort by',
        entries: [
          for (final MapEntry(key: sort, value: (label, symbol))
              in _sorts.entries)
            GlassMenuEntry(
              label: label,
              symbol: symbol,
              selected: sort == value,
              onPressed: () => onChanged(sort),
            ),
        ],
      );
}

/// The filters in use, as capsules that a tap takes away.
class _ChosenFilters extends StatelessWidget {
  const _ChosenFilters({required this.state, required this.onChanged});

  final SearchFilterState state;
  final ValueChanged<SearchFilterState> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: SizedBox(
          height: GenrePill.height,
          child: ListView(
            scrollDirection: Axis.horizontal,
            padding: AppDesign.rowInsets(context),
            children: [
              for (final (label, rest) in [
                if (state.isIdSearch)
                  ('Number ${state.id}', state.copyWith(id: ''))
                else
                  ..._filterLabels(state),
              ])
                GenrePill(
                  label: label,
                  semanticsLabel: 'Remove $label',
                  icon: SF.close,
                  selected: false,
                  ink: Theme.of(context).colorScheme.onSurface,
                  onTap: () => onChanged(rest),
                ),
            ],
          ),
        ),
      );
}

class _SearchSpinner extends StatelessWidget {
  const _SearchSpinner();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(28),
        child: SizedBox.square(
          dimension: 24,
          child: CircularProgressIndicator(
            strokeWidth: 2.5,
            semanticsLabel: 'Searching',
          ),
        ),
      );
}

/// Under the last poster.
class _SearchFooter extends StatelessWidget {
  const _SearchFooter({
    required this.count,
    required this.hidden,
    required this.more,
    required this.failed,
    required this.onRetry,
  });

  final int count;

  /// How many the filters leave out.
  final int hidden;

  /// Whether there is another page.
  final bool more;

  /// Whether that page couldn't be loaded.
  final bool failed;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (failed) {
      return Padding(
        padding: const EdgeInsets.only(top: 12),
        child: Center(
          child: TextButton(
            onPressed: onRetry,
            child: const Text('Couldn\'t load more. Try again'),
          ),
        ),
      );
    }
    if (more) return const Center(child: _SearchSpinner());
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Text(
        [
          count == 1 ? '1 title' : '$count titles',
          if (hidden > 0) '$hidden hidden',
        ].join(' · '),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall
            ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
      ),
    );
  }
}
