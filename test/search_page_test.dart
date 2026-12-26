import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:kazumi/bean/card/poster_tile.dart';
import 'package:kazumi/modules/search/search_history_module.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';
import 'package:kazumi/pages/search/browse_art.dart';
import 'package:kazumi/pages/search/search_controller.dart';
import 'package:kazumi/pages/search/search_page.dart';
import 'package:kazumi/repositories/collect_repository.dart';
import 'package:kazumi/repositories/search_history_repository.dart';
import 'package:kazumi/request/apis/anilist_api.dart';
import 'package:kazumi/request/core/dio_factory.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

/// Stands in for AniList: every search finds three shows named after it.
class _AniList implements HttpClientAdapter {
  final searches = <Map<String, dynamic>>[];
  int coverRequests = 0;
  bool broken = false;

  /// Holds answers back until it completes.
  Completer<void>? held;

  @override
  void close({bool force = false}) {}

  @override
  Future<ResponseBody> fetch(RequestOptions options, Stream<Uint8List>? body,
      Future<void>? cancelled) async {
    final asked = options.data as Map;
    final variables = Map<String, dynamic>.from(asked['variables'] as Map);
    if (broken) {
      throw DioException.connectionError(
          requestOptions: options, reason: 'none');
    }
    final Map<String, dynamic> data;
    if (variables['perPage'] == 8) {
      coverRequests++;
      data = {
        for (var i = 0; i < discoverGenres.length; i++)
          'p$i': {
            'media': [
              for (final id in [1, i + 2])
                {
                  'id': id,
                  'coverImage': {'extraLarge': '', 'color': '#336699'},
                },
            ],
          },
      };
    } else {
      searches.add(variables);
      await held?.future;
      final words = variables['search_0'] ?? 'everything';
      data = {
        'p0': {
          'media': [
            if (words != 'nothing')
              for (var i = 1; i <= 3; i++)
                {
                  'id': i,
                  'title': {'english': '$words $i'},
                },
          ],
        },
      };
    }
    return ResponseBody.fromString(jsonEncode({'data': data}), 200, headers: {
      Headers.contentTypeHeader: [Headers.jsonContentType],
    });
  }
}

void main() {
  late Directory directory;
  late _AniList aniList;
  late SearchPageController controller;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    directory = await Directory.systemTemp.createTemp('starumi_search_');
    PathProviderPlatform.instance = _TestPaths(directory.path);
    Hive.init(directory.path);
    await GStorage.init();
    // Kept from here on, since a page under test can't wait for the storage.
    DioFactory.apiDio.httpClientAdapter = _AniList();
    await BrowseArt().load();
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  setUp(() async {
    aniList = _AniList();
    DioFactory.apiDio.httpClientAdapter = aniList;
    controller =
        SearchPageController(CollectRepository(), _MemoryHistory());
  });

  /// Lets answers come in without waiting for spinners to stop.
  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 50));
    }
  }

  Future<void> open(WidgetTester tester, [String query = '']) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final art = BrowseArt();
    await tester.pumpWidget(MaterialApp(
      home: SearchPage(controller: controller, art: art, initialQuery: query),
    ));
    await settle(tester);
  }

  final field = find.byType(EditableText);
  List<String> kept() =>
      [for (final search in controller.searchHistories) search.keyword];
  List<Object?> asked() =>
      [for (final search in aniList.searches) search['search_0']];

  testWidgets('begins with the genres', (tester) async {
    await open(tester);
    expect(find.text('Browse'), findsOneWidget);
    expect(find.text('Recent'), findsNothing);
    expect(find.bySemanticsLabel(discoverGenres.first), findsOneWidget);
    expect(aniList.searches, isEmpty);
  });

  testWidgets('follows the typing when it rests, but keeps only what is sent',
      (tester) async {
    await open(tester);
    await tester.enterText(field, 'mo');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.enterText(field, 'moon');
    await tester.pump(const Duration(milliseconds: 460));
    await settle(tester);
    expect(asked(), ['moon']);
    expect(find.text('moon 1'), findsOneWidget);
    expect(find.text('Browse'), findsNothing);
    expect(kept(), isEmpty);

    await tester.testTextInput.receiveAction(TextInputAction.search);
    await settle(tester);
    expect(asked(), ['moon'], reason: 'It is already listed.');
    expect(kept(), ['moon']);
  });

  testWidgets('shows the last results until there are new ones',
      (tester) async {
    await open(tester, 'moon');
    expect(find.text('moon 1'), findsOneWidget);
    final held = aniList.held = Completer<void>();
    await tester.enterText(field, 'sun');
    await tester.pump(const Duration(milliseconds: 460));
    await settle(tester);
    expect(find.text('moon 1'), findsOneWidget);
    held.complete();
    await settle(tester);
    expect(find.text('moon 1'), findsNothing);
    expect(find.text('sun 1'), findsOneWidget);
  });

  testWidgets('an emptied field leads back to the beginning', (tester) async {
    await open(tester, 'moon');
    await tester.tap(find.bySemanticsLabel('Clear text'));
    await settle(tester);
    expect(find.text('Browse'), findsOneWidget);
    expect(find.text('Recent'), findsOneWidget);
    expect(find.text('moon'), findsOneWidget);
    expect(find.byType(PosterTile), findsNothing);
  });

  testWidgets('filters are capsules that a tap takes away', (tester) async {
    await open(tester, 'moon tag:Music season:2025Q3 score:7..');
    expect(tester.widget<EditableText>(field).controller.text, 'moon');
    final first = aniList.searches.single;
    expect(first['search_0'], 'moon');
    expect(first['genre_in_0'], ['Music']);
    expect(first['averageScore_greater_0'], 69);

    await tester.tap(find.bySemanticsLabel('Remove Music'));
    await settle(tester);
    expect(aniList.searches.last, isNot(contains('genre_in_0')));
    expect(aniList.searches.last['averageScore_greater_0'], 69);
    await tester.tap(find.bySemanticsLabel('Remove Summer 2025'));
    await settle(tester);
    await tester.tap(find.bySemanticsLabel('Remove Rated 7.0 or more'));
    await settle(tester);
    expect(find.bySemanticsLabel(RegExp('^Remove ')), findsNothing);
    expect(aniList.searches.last['search_0'], 'moon');
    // Only what was looked for at first, not every step from there.
    expect(kept(), hasLength(1));
  });

  testWidgets('the filters count however their sheet is closed',
      (tester) async {
    await open(tester);
    await tester.tap(find.bySemanticsLabel('Filters'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Fantasy').last);
    await tester.tap(find.text('Romance').last);
    await tester.pump();
    await tester.tapAt(const Offset(195, 20));
    await tester.pump(const Duration(seconds: 1));
    await settle(tester);
    expect(aniList.searches.single['genre_in_0'], ['Fantasy', 'Romance']);
    expect(find.bySemanticsLabel('Remove Fantasy'), findsOneWidget);
    expect(find.text('everything 1'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
  });

  testWidgets('says when nothing was found, and when nothing answered',
      (tester) async {
    await open(tester, 'nothing');
    expect(find.text('No results'), findsOneWidget);

    aniList.broken = true;
    await tester.enterText(field, 'moon');
    await tester.pump(const Duration(milliseconds: 460));
    await settle(tester);
    expect(find.text('Couldn\'t search'), findsOneWidget);
    aniList.broken = false;
    await tester.tap(find.text('Try again'));
    await settle(tester);
    expect(find.text('moon 1'), findsOneWidget);
  });

  testWidgets('a swipe removes one of the recent searches', (tester) async {
    await controller.remember('moon');
    await controller.remember('tag:Music sort:score');
    await open(tester);
    expect(find.text('Music · By rating'), findsOneWidget);
    await tester.drag(find.text('moon'), const Offset(-300, 0));
    await tester.pumpAndSettle();
    expect(kept(), ['tag:Music sort:score']);
    await tester.tap(find.text('Clear'));
    await settle(tester);
    expect(find.text('Recent'), findsNothing);
  });

  test('each genre gets a show of its own, looked up only once', () async {
    final covers = BrowseArt.choose([
      for (var i = 0; i < discoverGenres.length; i++)
        [const ShowCover(1, 'a', ''), ShowCover(i + 2, 'b', '')],
    ]);
    expect(covers.values.map((cover) => cover.showId).toSet(),
        hasLength(discoverGenres.length));

    await GStorage.putSetting(SettingsKeys.browseArt, '');
    final art = BrowseArt();
    await art.load();
    expect(art[discoverGenres.first]?.showId, 1);
    final later = BrowseArt();
    await later.load();
    expect(later[discoverGenres.last]?.color, '#336699');
    expect(aniList.coverRequests, 1);
  });
}

class _MemoryHistory extends SearchHistoryRepository {
  final _searches = <SearchHistory>[];
  int _time = 0;

  @override
  List<SearchHistory> getAllHistories() => [..._searches.reversed];

  @override
  Future<bool> saveHistory(String keyword) async {
    _searches.add(SearchHistory(keyword, _time++));
    return true;
  }

  @override
  Future<void> deleteHistory(SearchHistory history) async =>
      _searches.remove(history);

  @override
  Future<void> clearAllHistories() async => _searches.clear();

  @override
  Future<void> deleteDuplicates(String keyword) async =>
      _searches.removeWhere((search) => search.keyword == keyword);

  @override
  bool isHistoryFull(int maxCount) => _searches.length >= maxCount;

  @override
  Future<void> deleteOldest() async => _searches.removeAt(0);
}

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;
}
