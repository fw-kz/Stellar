import 'package:dio/dio.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/bangumi/bangumi_relation.dart';
import 'package:kazumi/modules/bangumi/bangumi_tag.dart';
import 'package:kazumi/request/core/dio_factory.dart';
import 'package:kazumi/request/core/network_error_mapper.dart';

/// English show info from AniList (https://docs.anilist.co).
///
/// AniList records are mapped onto [BangumiItem] so the rest of the app, which
/// was written for Bangumi, keeps working unchanged. IDs are AniList IDs and
/// must never be sent to a Bangumi account.
class AniListApi {
  AniListApi._();

  static const endpoint = 'https://graphql.anilist.co';

  /// AniList keeps a short fixed list of genres; everything else is a tag.
  static const genreNames = {
    'Action', 'Adventure', 'Comedy', 'Drama', 'Fantasy', 'Horror', //
    'Mahou Shoujo', 'Mecha', 'Music', 'Mystery', 'Psychological', 'Romance',
    'Sci-Fi', 'Slice of Life', 'Sports', 'Supernatural', 'Thriller',
  };

  static const _card = '''
id type format isAdult status episodes averageScore popularity
title { romaji english native }
synonyms
description(asHtml: false)
startDate { year month day }
coverImage { extraLarge large medium }
bannerImage
genres
nextAiringEpisode { airingAt episode }
''';

  static const _full = '''
$_card
tags { name rank isMediaSpoiler }
rankings { rank type allTime }
stats { scoreDistribution { score amount } }
''';

  static Future<Map<String, dynamic>> _query(
    String query, [
    Map<String, dynamic> variables = const {},
  ]) async {
    try {
      final response = await DioFactory.apiDio.post<Map<String, dynamic>>(
        endpoint,
        data: {'query': query, 'variables': variables},
        options: Options(
          contentType: Headers.jsonContentType,
          responseType: ResponseType.json,
          headers: {'accept': 'application/json'},
        ),
      );
      final data = response.data?['data'];
      if (data is! Map) throw const FormatException('Empty AniList response');
      return Map<String, dynamic>.from(data);
    } on DioException catch (e) {
      throw await NetworkErrorMapper.mapException(e);
    }
  }

  /// Variables left null are not declared, because AniList treats an explicit
  /// null filter as "must be null".
  static Future<List<BangumiItem>> page({
    int page = 1,
    int perPage = 24,
    String? search,
    List<String> genres = const [],
    List<String> tags = const [],
    List<String> sort = const ['TRENDING_DESC'],
    String? season,
    int? seasonYear,
    String? status,
    int? startAfter,
    int? startBefore,
    int? scoreAbove,
    int? scoreBelow,
  }) async {
    final filters = <String, (String, Object)>{
      if (search != null && search.isNotEmpty) 'search': ('String', search),
      if (genres.isNotEmpty) 'genre_in': ('[String]', genres),
      if (tags.isNotEmpty) 'tag_in': ('[String]', tags),
      if (season != null) 'season': ('MediaSeason', season),
      if (seasonYear != null) 'seasonYear': ('Int', seasonYear),
      if (status != null) 'status': ('MediaStatus', status),
      if (startAfter != null)
        'startDate_greater': ('FuzzyDateInt', startAfter),
      if (startBefore != null) 'startDate_lesser': ('FuzzyDateInt', startBefore),
      if (scoreAbove != null) 'averageScore_greater': ('Int', scoreAbove),
      if (scoreBelow != null) 'averageScore_lesser': ('Int', scoreBelow),
    };
    final declared =
        filters.entries.map((e) => ', \$${e.key}: ${e.value.$1}').join();
    final used = filters.keys.map((key) => ', $key: \$$key').join();
    final data = await _query(
      'query (\$page: Int, \$perPage: Int, \$sort: [MediaSort]$declared) {'
      ' Page(page: \$page, perPage: \$perPage) {'
      ' media(type: ANIME, isAdult: false, sort: \$sort$used) { $_card } } }',
      {
        'page': page,
        'perPage': perPage,
        'sort': sort,
        for (final entry in filters.entries) entry.key: entry.value.$2,
      },
    );
    return parseMediaList(data['Page']?['media']);
  }

  static Future<BangumiItem?> media(int id) async {
    final data = await _query(
      'query (\$id: Int) { Media(id: \$id, type: ANIME) { $_full } }',
      {'id': id},
    );
    final media = data['Media'];
    return media is Map ? parseMedia(Map<String, dynamic>.from(media)) : null;
  }

  static Future<List<BangumiRelation>> relations(int id) async {
    final data = await _query(
      'query (\$id: Int) { Media(id: \$id, type: ANIME) { relations {'
      ' edges { relationType(version: 2) node { $_card } } } } }',
      {'id': id},
    );
    final edges = data['Media']?['relations']?['edges'];
    if (edges is! List) return const [];
    return [
      for (final edge in edges.whereType<Map>())
        if (edge['node'] is Map && edge['node']['type'] == 'ANIME')
          BangumiRelation(
            relation: titleCase('${edge['relationType'] ?? 'RELATED'}'),
            bangumiItem:
                parseMedia(Map<String, dynamic>.from(edge['node'] as Map)),
          ),
    ];
  }

  /// Shaped like Bangumi's character list, which the character cards read.
  static Future<List<Map<String, dynamic>>> characters(int id) async {
    final data = await _query(
      'query (\$id: Int) { Media(id: \$id, type: ANIME) {'
      ' characters(sort: [ROLE, RELEVANCE], perPage: 25) { edges { role'
      ' node { id name { full } image { large medium } }'
      ' voiceActors(language: JAPANESE) { id name { full }'
      ' image { large medium } } } } } }',
      {'id': id},
    );
    final edges = data['Media']?['characters']?['edges'];
    if (edges is! List) return const [];
    return [
      for (final edge in edges.whereType<Map>())
        if (edge['node'] is Map)
          {
            'id': edge['node']['id'],
            'type': 1,
            'name': edge['node']['name']?['full'] ?? '',
            'relation': switch (edge['role']) {
              'MAIN' => 'Main',
              'SUPPORTING' => 'Supporting',
              _ => 'Guest',
            },
            'images': _images(edge['node']['image']),
            'actors': [
              for (final actor in (edge['voiceActors'] as List? ?? const [])
                  .whereType<Map>()
                  .take(1))
                {
                  'id': actor['id'],
                  'type': 1,
                  'name': actor['name']?['full'] ?? '',
                  'images': _images(actor['image']),
                },
            ],
          },
    ];
  }

  static Future<List<Map<String, dynamic>>> staff(int id) async {
    final data = await _query(
      'query (\$id: Int) { Media(id: \$id, type: ANIME) {'
      ' studios(isMain: true) { nodes { id name } }'
      ' staff(sort: RELEVANCE, perPage: 25) { edges { role'
      ' node { id name { full } image { large medium } } } } } }',
      {'id': id},
    );
    final media = data['Media'];
    return [
      for (final studio
          in (media?['studios']?['nodes'] as List? ?? const []).whereType<Map>())
        {
          // Studios and people have separate ID ranges on AniList.
          'id': -(studio['id'] as int),
          'name': studio['name'] ?? '',
          'relation': 'Studio',
        },
      for (final edge
          in (media?['staff']?['edges'] as List? ?? const []).whereType<Map>())
        if (edge['node'] is Map)
          {
            'id': edge['node']['id'],
            'name': edge['node']['name']?['full'] ?? '',
            'relation': edge['role'] ?? '',
            'images': _images(edge['node']['image']),
          },
    ];
  }

  static Future<Map<String, dynamic>> character(int id) async {
    final data = await _query(
      'query (\$id: Int) { Character(id: \$id) { id name { full native }'
      ' image { large medium } description(asHtml: false) gender age bloodType'
      ' dateOfBirth { month day } } }',
      {'id': id},
    );
    final character = data['Character'];
    if (character is! Map) throw const FormatException('Unknown character');
    final birth = character['dateOfBirth'];
    final month = birth?['month'], day = birth?['day'];
    return {
      'id': character['id'],
      'name': character['name']?['native'] ?? '',
      'nameCN': character['name']?['full'] ?? '',
      'summary': cleanDescription('${character['description'] ?? ''}'),
      'images': _images(character['image']),
      'infobox': [
        if (character['gender'] != null)
          {'key': 'Gender', 'value': character['gender']},
        if (month is int && day is int && month >= 1 && month <= 12)
          {'key': 'Birthday', 'value': '$day ${_months[month - 1]}'},
        if (character['age'] != null) {'key': 'Age', 'value': character['age']},
        if (character['bloodType'] != null)
          {'key': 'Blood type', 'value': character['bloodType']},
      ],
    };
  }

  static const _months = [
    'January', 'February', 'March', 'April', 'May', 'June', //
    'July', 'August', 'September', 'October', 'November', 'December',
  ];

  static Map<String, dynamic> _images(Object? raw) {
    final image = raw is Map ? raw : const {};
    final large = '${image['large'] ?? image['medium'] ?? ''}';
    final medium = '${image['medium'] ?? image['large'] ?? ''}';
    return {'large': large, 'medium': medium, 'small': medium, 'grid': medium};
  }

  static List<BangumiItem> parseMediaList(Object? raw) => raw is! List
      ? const []
      : [
          for (final media in raw.whereType<Map>())
            parseMedia(Map<String, dynamic>.from(media)),
        ];

  static BangumiItem parseMedia(Map<String, dynamic> media) {
    final title = media['title'] as Map? ?? const {};
    String text(Object? value) => '${value ?? ''}'.trim();
    final english = text(title['english']);
    final romaji = text(title['romaji']);
    final native = text(title['native']);
    final display =
        [english, romaji, native].firstWhere((t) => t.isNotEmpty, orElse: () => 'Untitled');

    final date = media['startDate'] as Map? ?? const {};
    final year = date['year'], month = date['month'], day = date['day'];
    final start = year is int ? DateTime(year, month ?? 1, day ?? 1) : null;
    final airing = media['nextAiringEpisode'];
    final next = airing is Map && airing['airingAt'] is int
        ? DateTime.fromMillisecondsSinceEpoch((airing['airingAt'] as int) * 1000)
        : null;

    final cover = media['coverImage'] as Map? ?? const {};
    final votes = List<int>.filled(10, 0);
    final distribution = media['stats']?['scoreDistribution'];
    if (distribution is List) {
      for (final entry in distribution.whereType<Map>()) {
        final score = entry['score'], amount = entry['amount'];
        if (score is int && amount is int && score >= 10 && score <= 100) {
          votes[(score ~/ 10) - 1] += amount;
        }
      }
    }
    final hasVotes = votes.any((count) => count > 0);
    final rank = (media['rankings'] as List? ?? const [])
        .whereType<Map>()
        .where((r) => r['type'] == 'RATED' && r['allTime'] == true)
        .map((r) => r['rank'])
        .whereType<int>()
        .firstOrNull;
    final genres = (media['genres'] as List? ?? const []).whereType<String>();
    final tags = (media['tags'] as List? ?? const [])
        .whereType<Map>()
        .where((tag) => tag['isMediaSpoiler'] != true)
        .take(12);
    final episodes = media['episodes'];

    return BangumiItem(
      id: media['id'] as int,
      type: 2,
      name: native.isNotEmpty ? native : display,
      nameCn: display,
      summary: cleanDescription(text(media['description'])),
      airDate: start == null
          ? ''
          : '${start.year}-${'${start.month}'.padLeft(2, '0')}-${'${start.day}'.padLeft(2, '0')}',
      airWeekday: (next ?? start)?.weekday ?? 0,
      rank: rank ?? 0,
      images: {
        'large': text(cover['extraLarge'] ?? cover['large']),
        'common': text(cover['large']),
        'medium': text(cover['medium']),
        'small': text(cover['medium']),
        'grid': text(cover['medium']),
        'banner': text(media['bannerImage']),
      },
      tags: [
        for (final genre in genres)
          BangumiTag(name: genre, count: 100, totalCount: 100),
        for (final tag in tags)
          BangumiTag(
              name: text(tag['name']), count: tag['rank'] ?? 0, totalCount: 100),
      ],
      // The alternative titles are what "search by another title" offers.
      alias: {
        romaji,
        native,
        ...(media['synonyms'] as List? ?? const []).whereType<String>(),
      }.where((t) => t.isNotEmpty && t != display).toList(),
      ratingScore: ((media['averageScore'] as num?) ?? 0) / 10,
      votes: hasVotes
          ? votes.reduce((a, b) => a + b)
          : (media['popularity'] as int? ?? 0),
      votesCount: hasVotes ? votes : [],
      info: episodes is int ? '$episodes episodes' : '',
      metaTags: genres.toList(),
    );
  }

  static String titleCase(String value) {
    final words = value.toLowerCase().replaceAll('_', ' ').trim();
    return words.isEmpty
        ? words
        : words[0].toUpperCase() + words.substring(1);
  }

  /// AniList descriptions carry light HTML and ~!spoiler!~ blocks.
  static String cleanDescription(String value) => value
      .replaceAll(RegExp(r'~!.*?!~', dotAll: true), '')
      .replaceAll(RegExp(r'<br\s*/?>', caseSensitive: false), '\n')
      .replaceAll(RegExp(r'<[^>]+>'), '')
      .replaceAllMapped(
          RegExp(r'\[([^\]]+)\]\([^)]*\)'), (match) => match.group(1)!)
      .replaceAll(RegExp(r'__|\*\*'), '')
      .replaceAll('&quot;', '"')
      .replaceAll('&#039;', "'")
      .replaceAll('&amp;', '&')
      .replaceAll('&lt;', '<')
      .replaceAll('&gt;', '>')
      .replaceAll(RegExp(r'\n{3,}'), '\n\n')
      .trim();
}
