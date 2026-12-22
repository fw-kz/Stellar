import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/request/apis/anilist_api.dart';
import 'package:kazumi/request/config/api_endpoints.dart';
import 'package:kazumi/request/clients/bangumi_client.dart';
import 'package:kazumi/request/core/network_exception.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/bangumi/bangumi_relation.dart';
import 'package:kazumi/modules/comments/comment_response.dart';
import 'package:kazumi/modules/characters/characters_response.dart';
import 'package:kazumi/modules/bangumi/episode_item.dart';
import 'package:kazumi/modules/character/character_full_item.dart';
import 'package:kazumi/modules/staff/staff_response.dart';
import 'package:kazumi/modules/bangumi/bangumi_collection.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/modules/collect/collect_type_mapper.dart';
import 'package:kazumi/modules/bangumi/bangumi_collection_type.dart';
import 'package:kazumi/modules/comments/comment_item.dart';
import 'package:kazumi/utils/search_parser.dart';
import 'package:kazumi/utils/async_rate_limiter.dart';

class BangumiSearchPage {
  const BangumiSearchPage({
    required this.items,
    required this.rawCount,
  });

  final List<BangumiItem> items;
  final int rawCount;
}

class BangumiApi {
  static final BangumiClient _client = BangumiClient.instance;
  static final AsyncRateLimiter _writeRateLimiter =
      AsyncRateLimiter(const Duration(milliseconds: 250));

  static Future<List<BangumiItem>> getBangumiList(
      {int rank = 0, String tag = '', int offset = 0}) async {
    try {
      return await AniListApi.page(
        page: offset ~/ 24 + 1,
        genres: [if (tag.isNotEmpty) tag],
        sort: const ['TRENDING_DESC', 'POPULARITY_DESC'],
      );
    } catch (e) {
      KazumiLogger().e('AniList: list failed', error: e);
      return [];
    }
  }

  static Future<List<BangumiItem>> getBangumiTrendsList(
          {int type = 2, int limit = 24, int offset = 0}) =>
      getBangumiList(offset: offset);

  static String buildBangumiMirrorPopularPath({
    String tag = '',
    int limit = 24,
    int offset = 0,
  }) {
    return Uri(
      path: ApiEndpoints.bangumiMirrorPopularSubjects,
      queryParameters: {
        if (tag.isNotEmpty) 'tag': tag,
        'limit': limit.toString(),
        'offset': offset.toString(),
      },
    ).toString();
  }

  static Future<List<BangumiItem>> getBangumiMirrorPopularSubjects(
          {String tag = '', int limit = 24, int offset = 0}) =>
      getBangumiList(tag: tag, offset: offset);

  static List<String> _buildNumberFilter<T extends num>(T? min, T? max) {
    return [
      if (min != null) '>=$min',
      if (max != null) '<=$max',
    ];
  }

  static Map<String, dynamic> buildBangumiSearchParams(
    String keyword, {
    List<String> tags = const [],
    String sort = 'heat',
    SearchDateRange? dateRange,
    SearchIntRange? rankRange,
    SearchDoubleRange? scoreRange,
    List<int> weekdays = const [],
  }) {
    final rankFilter = rankRange?.isValid == true
        ? _buildNumberFilter<int>(rankRange!.min, rankRange.max)
        : (sort == 'rank')
            ? [">0", "<=99999"]
            : [">=0", "<=99999"];

    final filter = <String, dynamic>{
      "type": [2],
      "tag": tags,
      "rank": rankFilter,
      "nsfw": false
    };

    if (dateRange?.isValid == true) {
      filter["air_date"] = [">=${dateRange!.start}", "<${dateRange.end}"];
    }
    if (scoreRange?.isValid == true) {
      filter["rating"] =
          _buildNumberFilter<double>(scoreRange!.min, scoreRange.max);
    }
    if (weekdays.isNotEmpty) {
      filter["air_weekday"] = weekdays.toSet().toList()..sort();
    }

    return <String, dynamic>{
      'keyword': keyword,
      'sort': sort,
      "filter": filter,
    };
  }

  static Future<BangumiSearchPage?> bangumiSearch(String keyword,
      {List<String> tags = const [],
      int limit = 20,
      int offset = 0,
      String sort = 'heat',
      SearchDateRange? dateRange,
      SearchIntRange? rankRange,
      SearchDoubleRange? scoreRange,
      List<int> weekdays = const []}) async {
    List<BangumiItem> bangumiList = [];

    int? fuzzy(String date) =>
        int.tryParse(date.split(' ').first.replaceAll('-', ''));
    try {
      final results = await AniListApi.page(
        page: offset ~/ limit + 1,
        perPage: limit,
        search: keyword.trim(),
        genres: tags.where(AniListApi.genreNames.contains).toList(),
        tags: tags
            .where((tag) => !AniListApi.genreNames.contains(tag))
            .toList(),
        sort: switch (sort) {
          'rank' || 'score' => const ['SCORE_DESC'],
          'match' when keyword.trim().isNotEmpty => const ['SEARCH_MATCH'],
          _ => const ['POPULARITY_DESC'],
        },
        startAfter:
            dateRange?.isValid == true ? fuzzy(dateRange!.start) : null,
        startBefore: dateRange?.isValid == true ? fuzzy(dateRange!.end) : null,
        scoreAbove: scoreRange?.min == null
            ? null
            : (scoreRange!.min! * 10).floor() - 1,
        scoreBelow:
            scoreRange?.max == null ? null : (scoreRange!.max! * 10).ceil() + 1,
      );
      bangumiList = [
        for (final item in results)
          if (weekdays.isEmpty || weekdays.contains(item.airWeekday)) item,
      ];
      return BangumiSearchPage(items: bangumiList, rawCount: results.length);
    } catch (e) {
      KazumiLogger().e('AniList: search failed', error: e);
      return null;
    }
  }

  static Future<BangumiItem?> getBangumiInfoByID(int id,
      {bool personal = false}) async {
    try {
      return await AniListApi.media(id);
    } catch (e) {
      KazumiLogger().e('AniList: details failed', error: e);
      return null;
    }
  }

  static Future<List<BangumiRelation>> getBangumiRelationsByID(int id) async {
    return AniListApi.relations(id);
  }

  static Future<EpisodeInfo> getBangumiEpisodeByID(int id, int episode) async {
    // AniList has no episode titles, so the episode number is shown instead.
    return EpisodeInfo(id: 0, episode: episode, type: 0, name: '', nameCn: '');
  }

  static Future<List<EpisodeInfo>> getBangumiEpisodesByID(int id) async {
    return [];
  }

  // Discussions stay empty: AniList IDs don't match Bangumi's comment threads.
  static Future<CommentResponse> getBangumiCommentsByID(int id,
      {int offset = 0}) async {
    return CommentResponse.fromTemplate();
  }

  static Future<EpisodeCommentResponse> getBangumiCommentsByEpisodeID(
      int id) async {
    return EpisodeCommentResponse.fromTemplate();
  }

  static Future<CharacterCommentResponse> getCharacterCommentsByCharacterID(
      int id) async {
    return CharacterCommentResponse.fromTemplate();
  }

  static Future<StaffResponse> getBangumiStaffByID(int id) async {
    return StaffResponse.fromJson(await AniListApi.staff(id));
  }

  static Future<CharactersResponse> getCharatersByBangumiID(int id) async {
    return CharactersResponse.fromJson(await AniListApi.characters(id));
  }

  static Future<CharacterFullItem> getCharacterByCharacterID(int id) async {
    try {
      return CharacterFullItem.fromJson(await AniListApi.character(id));
    } catch (e) {
      KazumiLogger().e('AniList: character failed', error: e);
      return CharacterFullItem.fromTemplate();
    }
  }

  static Future<User?> getCurrentUser({String? accessToken}) async {
    try {
      final jsonData = await _client.get(
        ApiEndpoints.formatUrl(
            ApiEndpoints.bangumiAPIDomain + ApiEndpoints.bangumiUsernameByToken,
            []),
        requiresAuth: true,
        accessToken: accessToken,
      );
      if (jsonData['id'] != null) {
        return User.fromJson(Map<String, dynamic>.from(jsonData));
      }
    } catch (e) {
      KazumiLogger().e('Network: get current user failed', error: e);
      rethrow;
    }
    return null;
  }

  static Future<List<BangumiCollection>> getBangumiCollectibles({
    List<BangumiCollectionType> includeBangumiTypes = const [
      BangumiCollectionType.planToWatch,
      BangumiCollectionType.watched,
      BangumiCollectionType.watching,
      BangumiCollectionType.onHold,
      BangumiCollectionType.abandoned,
    ],
    required String username,
    int limit = 50,
    void Function(String message, int current, int total)? onProgress,
  }) async {
    final List<BangumiCollection> bangumiCollection = [];
    int failedItemCount = 0;
    int progressCurrent = 0;
    int progressTotal = 0;

    try {
      final rateLimiter = AsyncRateLimiter(const Duration(milliseconds: 200));
      const int concurrency = 3;

      Future<Map> fetchPageData(int offset, int pageLimit) async {
        await rateLimiter.acquire();
        final url = ApiEndpoints.formatUrl(
            ApiEndpoints.bangumiAPIDomain +
                ApiEndpoints.bangumiGetAllCollections,
            [username, pageLimit, offset]);
        final jsonData = await _client.get(
          url,
          requiresAuth: true,
        );
        if (jsonData is! Map || jsonData['data'] is! List) {
          KazumiLogger().e(
            'BangumiApi: invalid collection response format at offset=$offset',
          );
          throw const FormatException(
              'BangumiApi: Invalid collection response format');
        }
        return jsonData;
      }

      List<BangumiCollection> parsePageItems(List<dynamic> jsonList) {
        final List<BangumiCollection> items = [];
        for (dynamic jsonItem in jsonList) {
          if (jsonItem is Map) {
            try {
              final collection = BangumiCollection.fromJson(jsonItem);
              if (includeBangumiTypes.contains(collection.type)) {
                items.add(collection);
              }
            } catch (e) {
              KazumiLogger().e(
                'BangumiApi: parse collection item failed: ${e.toString()}',
                error: e,
              );
              failedItemCount++;
            }
          }
        }
        return items;
      }

      final firstPageJson = await fetchPageData(0, limit);
      final int? rawTotal = firstPageJson['total'] as int?;
      final serverLimit = (firstPageJson['limit'] as int?) ?? limit;
      final effectiveLimit = (serverLimit > 0) ? serverLimit : limit;
      final List<dynamic> firstPageList =
          firstPageJson['data'] as List<dynamic>;

      if (rawTotal == null) {
        KazumiLogger().e(
          'BangumiApi: missing or invalid total in collection response',
        );
        throw const FormatException(
            'BangumiApi: missing total in collection response');
      }
      final int total = rawTotal;

      final firstPageReceivedCount = firstPageList.length;
      final firstPageItems = parsePageItems(firstPageList);
      bangumiCollection.addAll(firstPageItems);
      progressCurrent += firstPageList.length;

      if (total > 0 && firstPageReceivedCount == 0) {
        KazumiLogger().e(
          'BangumiApi: received empty data on first page while total > 0 (total=$total)',
        );
        throw const FormatException(
            'BangumiApi: received empty data on first page while total > 0');
      }
      progressTotal = total;
      onProgress?.call(
        'Getting your Bangumi library',
        progressCurrent,
        progressTotal,
      );

      if (total == 0 || firstPageReceivedCount >= total) {
        KazumiLogger()
            .d('get Bangumi collection count: ${bangumiCollection.length}');
        KazumiLogger().d('get item failed count: $failedItemCount');
        return bangumiCollection;
      }

      final remainingOffsets = <int>[];
      for (int off = effectiveLimit; off < total; off += effectiveLimit) {
        remainingOffsets.add(off);
      }

      final Map<int, List<BangumiCollection>> pageResults = {};
      final offsetsQueue = List<int>.from(remainingOffsets);

      Future<void> worker() async {
        while (offsetsQueue.isNotEmpty) {
          final offset = offsetsQueue.removeAt(0);
          final pageJson = await fetchPageData(offset, effectiveLimit);
          final List<dynamic> jsonList = pageJson['data'] as List<dynamic>;
          final items = parsePageItems(jsonList);
          pageResults[offset] = items;

          progressCurrent += jsonList.length;
          onProgress?.call(
            'Getting your Bangumi library',
            progressCurrent > progressTotal ? progressTotal : progressCurrent,
            progressTotal,
          );

          if (jsonList.length < serverLimit &&
              offset + jsonList.length >= total) {
            offsetsQueue.clear();
            break;
          }
        }
      }

      final workerCount = remainingOffsets.length < concurrency
          ? remainingOffsets.length
          : concurrency;
      await Future.wait(List.generate(workerCount, (_) => worker()));

      final Set<int> seenBangumiIds =
          bangumiCollection.map((e) => e.bangumiId).toSet();
      for (final offset in remainingOffsets) {
        final items = pageResults[offset];
        if (items != null) {
          for (final item in items) {
            if (seenBangumiIds.add(item.bangumiId)) {
              bangumiCollection.add(item);
            }
          }
        }
      }
    } catch (e) {
      KazumiLogger().e('Network: get bangumi collection failed', error: e);
      rethrow;
    }
    KazumiLogger()
        .d('get Bangumi collection count: ${bangumiCollection.length}');
    KazumiLogger().d('get item failed count: $failedItemCount');
    return bangumiCollection;
  }

  static Future<bool> updateBangumiById(
      int id, Map<String, dynamic> data) async {
    await _writeRateLimiter.acquire();
    try {
      await _client.post(
        ApiEndpoints.formatUrl(
            ApiEndpoints.bangumiAPIDomain + ApiEndpoints.bangumiSetCollection,
            [id]),
        data: data,
        requiresAuth: true,
      );
      KazumiLogger().d('Update to Bangumi: Id: $id');
      return true;
    } on NetworkException catch (e) {
      String str;
      switch (e.statusCode) {
        case 400:
          str = 'Validation error';
          break;
        case 401:
          str = 'Unauthorized';
          break;
        case 404:
          str = 'User not found';
          break;
        default:
          str = 'Error $e';
      }
      KazumiLogger().e('BangumiApi: $str', error: e);
      return false;
    } catch (e) {
      KazumiLogger().e('Network: update bangumi collection failed', error: e);
      rethrow;
    }
  }

  static Future<bool> updateBangumiByType(int id, int localType) async {
    final type = CollectType.fromValue(localType).toBangumiCollectionType();
    if (type == null) {
      return false;
    }
    return await updateBangumiById(id, {'type': type.value});
  }

  static Future<bool> addOrUpdateBangumiEvaluationBySubjectID(
    int subjectID,
    int localType, {
    String? comment,
    int? rate,
    List<String>? tags,
  }) async {
    final bangumiType =
        CollectType.fromValue(localType).toBangumiCollectionType();
    if (bangumiType == null) {
      return false;
    }
    final data = <String, dynamic>{'type': bangumiType.value};
    if (comment != null) data['comment'] = comment;
    if (rate != null) data['rate'] = rate;
    if (tags != null) data['tags'] = tags;
    return updateBangumiById(subjectID, data);
  }
}
