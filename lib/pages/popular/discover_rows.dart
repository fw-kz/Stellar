import 'package:kazumi/request/apis/anilist_api.dart';

/// Which part of Discover is showing.
enum DiscoverKind {
  all([]),
  series(['TV', 'TV_SHORT', 'ONA']),
  films(['MOVIE']),
  fresh([]);

  const DiscoverKind(this.formats);

  /// AniList formats; empty for every kind of show.
  final List<String> formats;
}

/// The genre list behind the Categories button and the rows, in order.
const discoverGenres = [
  'Action',
  'Fantasy',
  'Romance',
  'Comedy',
  'Adventure',
  'Drama',
  'Isekai',
  'Shounen',
  'Supernatural',
  'Sci-Fi',
  'Slice of Life',
  'Mystery',
  'Thriller',
  'Psychological',
  'Sports',
  'Horror',
  'Mecha',
  'Music',
];

/// One sideways row, which also opens as a full page.
class DiscoverRow {
  const DiscoverRow(this.title, this.query, {this.ranked = false, this.genre});

  /// Every show of one genre. Isekai and Shounen are tags on AniList.
  factory DiscoverRow.genre(String name, DiscoverKind kind) => DiscoverRow(
        name,
        const ShowQuery(sort: ['POPULARITY_DESC']).copyWith(
          formats: kind.formats,
          genres: AniListApi.genreNames.contains(name) ? [name] : const [],
          tags: AniListApi.genreNames.contains(name) ? const [] : [name],
        ),
        genre: name,
      );

  final String title;
  final ShowQuery query;

  /// Shows big numbers beside the first ten.
  final bool ranked;
  final String? genre;
}

const _everything = ['TV', 'TV_SHORT', 'ONA', 'OVA', 'MOVIE', 'SPECIAL'];

/// AniList's anime seasons.
(String, int) seasonOf(DateTime date) => (
      const ['WINTER', 'SPRING', 'SUMMER', 'FALL'][(date.month - 1) ~/ 3],
      date.year,
    );

List<DiscoverRow> discoverRows(DiscoverKind kind, DateTime now) {
  final (season, year) = seasonOf(now);
  final formats = kind.formats.isEmpty ? _everything : kind.formats;
  if (kind == DiscoverKind.fresh) {
    return [
      DiscoverRow('Trending now', ShowQuery(formats: formats)),
      DiscoverRow(
        'New this season',
        ShowQuery(
          formats: formats,
          season: season,
          seasonYear: year,
          sort: const ['START_DATE_DESC'],
          startBefore: _fuzzy(now.add(const Duration(days: 1))),
        ),
      ),
      DiscoverRow(
        'Airing now',
        ShowQuery(
          formats: formats,
          status: 'RELEASING',
          sort: const ['POPULARITY_DESC'],
        ),
      ),
      DiscoverRow(
        'New films',
        ShowQuery(
          formats: DiscoverKind.films.formats,
          startAfter: _fuzzy(DateTime(now.year - 1, now.month, now.day)),
          startBefore: _fuzzy(now.add(const Duration(days: 1))),
          sort: const ['POPULARITY_DESC'],
        ),
      ),
      DiscoverRow(
        'Coming soon',
        ShowQuery(
          formats: formats,
          status: 'NOT_YET_RELEASED',
          sort: const ['POPULARITY_DESC'],
        ),
      ),
    ];
  }
  final films = kind == DiscoverKind.films;
  return [
    DiscoverRow('Top 10 right now', ShowQuery(formats: formats), ranked: true),
    DiscoverRow(
      // Too few films open in one season to fill a row.
      films ? 'Popular this year' : 'Popular this season',
      ShowQuery(
        formats: formats,
        season: films ? null : season,
        seasonYear: year,
        sort: const ['POPULARITY_DESC'],
      ),
    ),
    DiscoverRow(
      'Most popular of all time',
      ShowQuery(formats: formats, sort: const ['POPULARITY_DESC']),
    ),
    DiscoverRow(
      'Top rated',
      ShowQuery(formats: formats, sort: const ['SCORE_DESC']),
    ),
    for (final genre in discoverGenres) DiscoverRow.genre(genre, kind),
  ];
}

int _fuzzy(DateTime date) =>
    date.year * 10000 + date.month * 100 + date.day;
