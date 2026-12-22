import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/request/apis/anilist_api.dart';

void main() {
  test('maps an AniList record, preferring the English title', () {
    final item = AniListApi.parseMedia({
      'id': 42,
      'title': {'english': 'Test Show', 'romaji': 'Tesuto', 'native': 'テスト'},
      'synonyms': ['TS', 'Test Show'],
      'description': 'One.<br><br><i>Two</i> ~!secret!~',
      'episodes': 12,
      'averageScore': 83,
      'popularity': 900,
      'startDate': {'year': 2026, 'month': 1, 'day': 5},
      'coverImage': {'extraLarge': 'https://x/xl.jpg', 'medium': 'https://x/m.jpg'},
      'genres': ['Drama'],
      'stats': {
        'scoreDistribution': [
          {'score': 80, 'amount': 3},
          {'score': 90, 'amount': 2},
        ]
      },
    });
    expect(item.nameCn, 'Test Show');
    expect(item.name, 'テスト');
    expect(item.alias, ['Tesuto', 'テスト', 'TS']);
    expect(item.summary, 'One.\n\nTwo');
    expect(item.airDate, '2026-01-05');
    expect(item.airWeekday, DateTime.monday);
    expect(item.ratingScore, 8.3);
    expect(item.votes, 5);
    expect(item.info, '12 episodes');
  });

  test('copes with a sparse record', () {
    final item = AniListApi.parseMedia({
      'id': 1,
      'title': {'romaji': 'Only Romaji'},
      'startDate': {'year': null},
    });
    expect(item.nameCn, 'Only Romaji');
    expect(item.airDate, isEmpty);
    expect(item.votesCount, isEmpty);
  });
}
