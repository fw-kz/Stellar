import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/modules/roads/road_module.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';
import 'package:kazumi/pages/video/video_controller.dart';
import 'package:kazumi/request/apis/anilist_api.dart';
import 'package:kazumi/services/show_details_service.dart';
import 'package:kazumi/utils/show_palette.dart';

void main() {
  final now = DateTime.utc(2026, 1, 10);

  test('names episodes, fills gaps and leaves out ones still to air', () {
    final episodes = ShowDetailsService.parseEpisodes({
      'episodes': {
        '1': {'title': {'en': 'The Start'}, 'airDateUtc': '2025-12-20T00:00:00Z'},
        '2': {'title': {'en': 'Episode 2'}, 'airDateUtc': '2025-12-27T00:00:00Z'},
        '4': {'title': {'en': 'Later'}, 'airDateUtc': '2026-01-17T00:00:00Z'},
        'S1': {'title': {'en': 'Special'}},
      },
    }, total: 12, now: now);
    expect(episodes.map((e) => e.label), ['The Start', 'Episode 2', 'Episode 3']);
  });

  test('lists a finished show from its count alone', () {
    expect(ShowDetailsService.parseEpisodes(const {}, total: 3, now: now).length, 3);
    expect(ShowDetailsService.parseEpisodes(const {}, now: now), isEmpty);
  });

  test('finds an episode by its title, then by its place', () {
    final roads = [
      Road(name: 'a', data: ['x0', 'x1', 'x2'], identifier: ['PV', 'Episode 1', 'Episode 2']),
      Road(name: 'b', data: ['y13', 'y14'], identifier: ['第13话', '第14话']),
    ];
    expect(locateEpisode(roads, 2), (episode: 3, road: 0));
    expect(locateEpisode(roads, 14), (episode: 2, road: 1));
    expect(locateEpisode([roads[1]], 1), (episode: 1, road: 0));
    expect(locateEpisode(roads, 99), isNull);
  });

  test('builds one request for several lists', () {
    final (query, variables) = AniListApi.buildPages(const [
      ShowQuery(genres: ['Action']),
      ShowQuery(tags: ['Isekai'], formats: ['MOVIE']),
    ]);
    expect(query, contains(r'genre_in: $genre_in_0'));
    expect(query, contains(r'$format_in_1: [MediaFormat]'));
    expect(query, isNot(contains(r'$season_0')));
    expect(variables['tag_in_1'], ['Isekai']);
  });

  test('puts shows suggested more than once first and drops watched ones', () {
    Map<String, dynamic> node(int id) => {
          'mediaRecommendation': {
            'id': id, 'type': 'ANIME', 'title': {'english': '$id'},
          },
        };
    Map<String, dynamic> media(List<int> ids) => {
          'recommendations': {'nodes': [for (final id in ids) node(id)]},
        };
    final ranked = AniListApi.rankRecommendations([
      media([10, 11, 1]),
      media([12, 11]),
    ], {1, 2});
    expect(ranked.map((item) => item.id), [11, 10, 12]);
  });

  test('rows follow the agreed order', () {
    final rows = discoverRows(DiscoverKind.all, DateTime(2026, 12, 26));
    expect(rows.take(5).map((row) => row.title), [
      'Top 10 right now', 'Popular this season', 'Most popular of all time',
      'Top rated', 'Action',
    ]);
    expect(rows.last.title, 'Music');
    expect(rows[1].query.season, 'FALL');
    expect(rows.firstWhere((r) => r.title == 'Isekai').query.tags, ['Isekai']);
    expect(discoverRows(DiscoverKind.films, DateTime(2026)).first.query.formats,
        ['MOVIE']);
  });

  test('cover colours always leave text readable', () {
    double contrast(Color a, Color b) {
      final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
      return x > y ? x / y : y / x;
    }
    for (var hue = 0; hue < 360; hue += 15) {
      final palette =
          ShowPalette.from(HSLColor.fromAHSL(1, hue.toDouble(), 1, 0.5).toColor());
      const white = Color(0xFFFFFFFF), black = Color(0xFF000000);
      expect(contrast(palette.background, white), greaterThan(7));
      expect(contrast(palette.surface, white), greaterThan(4.5));
      expect(contrast(palette.accent, black), greaterThan(7));
      expect(contrast(palette.accent, palette.background), greaterThan(4.5));
    }
    expect(ShowPalette.parse(''), isNull);
    expect(ShowPalette.parse('#808080'), same(ShowPalette.neutral));
  });
}
