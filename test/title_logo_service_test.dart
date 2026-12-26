import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/services/title_logo_service.dart';

void main() {
  test('accepts only real IMDb IDs', () {
    expect(TitleLogoService.imdbId({'imdb_id': 'tt2560140'}), 'tt2560140');
    expect(TitleLogoService.imdbId({'imdb_id': null}), isNull);
    expect(TitleLogoService.imdbId({'imdb_id': '../evil'}), isNull);
    expect(TitleLogoService.imdbId(null), isNull);
  });

  test('looks later seasons up by the name of the whole show', () {
    expect(TitleLogoService.withoutSeason('Demo Show Season 2'), 'Demo Show');
    expect(
        TitleLogoService.withoutSeason('Demo Show 3rd Season'), 'Demo Show');
    expect(TitleLogoService.withoutSeason('Demo: The Final Season Part 2'),
        'Demo');
    expect(TitleLogoService.withoutSeason('Demo Show II'), 'Demo Show');
    expect(TitleLogoService.withoutSeason('Partners'), 'Partners');
    expect(
      TitleLogoService.searchNames(['Demo: Second Tale', 'Demo 2nd Season', 'デモ']),
      ['Demo: Second Tale', 'Demo 2nd Season', 'Demo'],
    );
  });

  test('picks the entry with the same name from the right time', () {
    final metas = [
      {'id': 'tt3', 'name': 'Demo Shows', 'releaseInfo': '2010'},
      {'id': 'tt2', 'name': 'Demo Show', 'releaseInfo': '2023–'},
      {'id': 'tt1', 'name': 'DEMO SHOW!', 'releaseInfo': '1999–'},
    ];
    expect(TitleLogoService.match(metas, 'Demo Show', 1999), 'tt1');
    expect(TitleLogoService.match(metas, 'Demo Show', 2024), 'tt2');
    expect(TitleLogoService.match(metas, 'Other', 2024), isNull);
    expect(TitleLogoService.match(null, 'Demo Show', 2024), isNull);
  });

  test('rejects artwork that would vanish on black', () {
    List<int> pixels(List<int> rgba) => [for (var i = 0; i < 100; i++) ...rgba];
    expect(
      TitleLogoService.isLegibleOnBlack(pixels([20, 16, 30, 255])),
      isFalse,
    );
    expect(
      TitleLogoService.isLegibleOnBlack(pixels([255, 255, 255, 255])),
      isTrue,
    );
    // Dark letters with a bright outline still read.
    expect(
      TitleLogoService.isLegibleOnBlack([
        ...pixels([10, 10, 10, 255]),
        ...pixels([200, 20, 30, 255]),
      ]),
      isTrue,
    );
    // Fully transparent pictures have nothing to show.
    expect(
      TitleLogoService.isLegibleOnBlack(pixels([255, 255, 255, 0])),
      isFalse,
    );
  });
}
