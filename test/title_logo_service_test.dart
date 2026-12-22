import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/services/title_logo_service.dart';

void main() {
  test('prefers English artwork and skips opaque icons', () {
    final found = TitleLogoService.candidates({
      'mappings': {'imdb_id': 'tt2560140'},
      'images': [
        {'coverType': 'Poster', 'url': 'https://x/clearlogo/poster.png'},
        {'coverType': 'Clearlogo', 'url': 'https://x/icons/old.jpg'},
        {'coverType': 'Clearlogo', 'url': 'https://x/clearlogo/new.png'},
      ],
    });
    expect(found.map((art) => art.url), [
      'https://images.metahub.space/logo/medium/tt2560140/img',
      'https://x/clearlogo/new.png',
    ]);
    expect(found.map((art) => art.english), [true, false]);
  });

  test('copes with shows nothing is known about', () {
    expect(TitleLogoService.candidates(const {}), isEmpty);
    expect(
      TitleLogoService.candidates({
        'mappings': {'imdb_id': null},
        'images': null,
      }),
      isEmpty,
    );
    expect(
      TitleLogoService.candidates({
        'mappings': {'imdb_id': '../evil'},
      }),
      isEmpty,
    );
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
