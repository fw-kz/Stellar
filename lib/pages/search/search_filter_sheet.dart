part of 'search_page.dart';

class _SearchFilters {
  const _SearchFilters({
    required this.state,
    required this.hideWatched,
    required this.hideDropped,
  });

  final SearchFilterState state;
  final bool hideWatched;
  final bool hideDropped;

  /// Whether AniList would be asked the same.
  bool sameSearch(_SearchFilters other) =>
      SearchParser.fromFilterState(state) ==
      SearchParser.fromFilterState(other.state);

  _SearchFilters copyWith({
    SearchFilterState? state,
    bool? hideWatched,
    bool? hideDropped,
  }) =>
      _SearchFilters(
        state: state ?? this.state,
        hideWatched: hideWatched ?? this.hideWatched,
        hideDropped: hideDropped ?? this.hideDropped,
      );
}

/// Whichever way the sheet is closed, what was chosen counts.
Future<_SearchFilters> _showFilterSheet(
    BuildContext context, _SearchFilters filters) async {
  final chosen = ValueNotifier(filters);
  await showPaneSheet(context, _FilterPage(chosen), maxHeightFactor: 0.88);
  final result = chosen.value;
  // The sheet is still sliding away and listens until it is gone.
  Future<void>.delayed(const Duration(seconds: 1), chosen.dispose);
  return result;
}

class _FilterPage extends StatelessWidget {
  const _FilterPage(this.chosen);

  final ValueNotifier<_SearchFilters> chosen;

  void _change(SearchFilterState Function(SearchFilterState now) change) {
    final now = chosen.value;
    chosen.value = now.copyWith(state: change(now.state.copyWith(id: '')));
  }

  void _toggleGenre(String genre) => _change((now) => now.copyWith(
        tags: now.tags.contains(genre)
            ? [
                for (final tag in now.tags)
                  if (tag != genre) tag,
              ]
            : [...now.tags, genre],
      ));

  void _toggleDay(int day) => _change((now) => now.copyWith(
        weekdays: [
          for (var other = 1; other <= 7; other++)
            if (now.weekdays.contains(other) != (other == day)) other,
        ],
      ));

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: chosen,
        builder: (context, filters, _) {
          final state = filters.state;
          final ink = Theme.of(context).colorScheme.onSurface;
          final genres = {...discoverGenres, ...state.tags};
          final score = state.scoreRange?.min ?? 0;
          return PanePage(
            title: 'Filters',
            actions: [
              if (_filterLabels(state).isNotEmpty ||
                  filters.hideWatched ||
                  filters.hideDropped)
                PaneButton(
                  icon: SF.reset,
                  label: 'Reset',
                  onPressed: () => chosen.value = _SearchFilters(
                    state: SearchFilterState(
                        keyword: state.keyword, sort: state.sort),
                    hideWatched: false,
                    hideDropped: false,
                  ),
                ),
            ],
            children: [
              const SizedBox(height: 6),
              const PaneHeading('Genre'),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 2, 11, 20),
                child: Wrap(
                  runSpacing: 9,
                  children: [
                    for (final genre in genres)
                      _FilterPill(
                        label: genre,
                        selected: state.tags.contains(genre),
                        ink: ink,
                        onTap: () => _toggleGenre(genre),
                      ),
                  ],
                ),
              ),
              PaneSection(
                title: 'Release',
                children: [
                  PaneRow(
                    title: 'Season',
                    note: state.season.isNotEmpty
                        ? _seasonLabel(state.season)
                        : switch (state.dateRange) {
                            final range? => _dateLabel(range),
                            null => 'Any',
                          },
                    leadsOn: true,
                    onPressed: () =>
                        PaneNavigator.of(context).push(_SeasonPage(chosen)),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 9, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('New episodes on',
                            style: Theme.of(context).textTheme.bodyLarge),
                        const SizedBox(height: 10),
                        Wrap(
                          runSpacing: 9,
                          children: [
                            for (final (i, day) in _weekdays.indexed)
                              _FilterPill(
                                label: day,
                                selected: state.weekdays.contains(i + 1),
                                ink: ink,
                                onTap: () => _toggleDay(i + 1),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              PaneSection(
                title: 'Rating',
                children: [
                  PaneSlider(
                    title: 'At least',
                    value: score,
                    min: 0,
                    max: 9,
                    step: 0.5,
                    label: (value) =>
                        value == 0 ? 'Any' : value.toStringAsFixed(1),
                    onChanged: (value) => _change((now) => now.copyWith(
                          scoreRange:
                              value == 0 ? null : SearchDoubleRange(min: value),
                        )),
                  ),
                ],
              ),
              PaneSection(
                title: 'Your library',
                children: [
                  _FilterSwitch(
                    title: 'Hide what you\'ve watched',
                    value: filters.hideWatched,
                    onChanged: (value) => chosen.value =
                        chosen.value.copyWith(hideWatched: value),
                  ),
                  _FilterSwitch(
                    title: 'Hide what you\'ve dropped',
                    value: filters.hideDropped,
                    onChanged: (value) => chosen.value =
                        chosen.value.copyWith(hideDropped: value),
                  ),
                ],
              ),
            ],
          );
        },
      );
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.selected,
    required this.ink,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final Color ink;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: GenrePill.height,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GenrePill(
                label: label, selected: selected, ink: ink, onTap: onTap),
          ],
        ),
      );
}

class _FilterSwitch extends StatelessWidget {
  const _FilterSwitch({
    required this.title,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => PaneRow(
        title: title,
        trailing: CupertinoSwitch(value: value, onChanged: onChanged),
        onPressed: () => onChanged(!value),
      );
}

/// The last twenty years of seasons, or two dates of one's own.
class _SeasonPage extends StatelessWidget {
  const _SeasonPage(this.chosen);

  final ValueNotifier<_SearchFilters> chosen;

  static List<String> _seasons(DateTime now) => [
        for (var year = now.year; year > now.year - 20; year--)
          for (var quarter = 4; quarter >= 1; quarter--)
            if (!DateTime(year, quarter * 3 - 2).isAfter(now)) '${year}Q$quarter',
      ];

  void _set({String season = '', SearchDateRange? dates}) {
    final filters = chosen.value;
    chosen.value = filters.copyWith(
        state: filters.state
            .copyWith(id: '', season: season, dateRange: dates));
  }

  Future<void> _pickDates(BuildContext context) async {
    final now = DateTime.now();
    final range = chosen.value.state.dateRange;
    final start = DateTime.tryParse(range?.start ?? '');
    final end = DateTime.tryParse(range?.end ?? '');
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(1960),
      lastDate: DateTime(now.year + 3, 12, 31),
      initialDateRange: start != null && end != null
          ? DateTimeRange(start: start, end: end)
          : null,
    );
    if (picked == null) return;
    _set(
      dates: SearchDateRange(
        start: formatDateTime(picked.start),
        end: formatDateTime(picked.end),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: chosen,
        builder: (context, filters, _) {
          final state = filters.state;
          final seasons = _seasons(DateTime.now());
          return PanePage.scrolling(
            title: 'Season',
            body: ListView(
              padding: EdgeInsets.only(
                  top: 6, bottom: MediaQuery.paddingOf(context).bottom),
              children: [
                PaneSection(
                  children: [
                    PaneRow(
                      title: 'Any season',
                      selected:
                          state.season.isEmpty && state.dateRange == null,
                      onPressed: _set,
                    ),
                    PaneRow(
                      title: 'Between two dates',
                      note: switch (state.dateRange) {
                        final range? => _dateLabel(range),
                        null => null,
                      },
                      leadsOn: true,
                      onPressed: () => _pickDates(context),
                    ),
                  ],
                ),
                PaneSection(
                  children: [
                    for (final season in {
                      if (state.season.isNotEmpty &&
                          !seasons.contains(state.season))
                        state.season,
                      ...seasons,
                    })
                      PaneRow(
                        title: _seasonLabel(season),
                        selected: state.season == season,
                        onPressed: () => _set(season: season),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      );
}
