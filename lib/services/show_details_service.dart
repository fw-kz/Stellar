import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:kazumi/request/core/dio_factory.dart';

/// One episode as listed on a show's page.
class EpisodeInfo {
  const EpisodeInfo({required this.number, this.title, this.airDate});

  final int number;

  /// English name, null when nobody has written one down.
  final String? title;
  final DateTime? airDate;

  String get label => title ?? 'Episode $number';
}

/// What ani.zip knows about an AniList show: other sites' IDs and episodes.
abstract final class ShowDetailsService {
  static final Map<int, Future<Map<String, dynamic>>> _lookups = {};

  /// Empty when the show isn't listed there.
  static Future<Map<String, dynamic>> lookup(int id) =>
      _lookups[id] ??= _fetch(id).catchError((Object error) {
        // Not kept, so the next visit tries again.
        _lookups.remove(id);
        throw error;
      });

  static Future<Map<String, dynamic>> _fetch(int id) async {
    try {
      final response = await DioFactory.apiDio.get<Map<String, dynamic>>(
        'https://api.ani.zip/mappings',
        queryParameters: {'anilist_id': id},
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      return response.data ?? const {};
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return const {};
      rethrow;
    }
  }

  static Future<List<EpisodeInfo>> episodes(int id, {int? total}) async {
    Map<String, dynamic> data;
    try {
      data = await lookup(id);
    } catch (_) {
      data = const {};
    }
    return parseEpisodes(data, total: total, now: DateTime.now());
  }

  /// Names come from ani.zip and [total], AniList's count, fills any gaps.
  /// Episodes that haven't aired yet are left out.
  @visibleForTesting
  static List<EpisodeInfo> parseEpisodes(
    Map<String, dynamic> data, {
    int? total,
    required DateTime now,
  }) {
    final found = <int, EpisodeInfo>{};
    final raw = data['episodes'];
    if (raw is Map) {
      for (final MapEntry(:key, :value) in raw.entries) {
        // Specials are filed as "S1", "S2" and so on.
        final number = int.tryParse('$key');
        if (number == null || number < 1 || value is! Map) continue;
        final titles = value['title'];
        final title =
            titles is Map ? '${titles['en'] ?? ''}'.trim() : '';
        final placeholder =
            RegExp(r'^(episode\s*\d+|tba|tbd)?$', caseSensitive: false);
        found[number] = EpisodeInfo(
          number: number,
          title: placeholder.hasMatch(title) ? null : title,
          airDate: DateTime.tryParse(
              '${value['airDateUtc'] ?? value['airDate'] ?? ''}'),
        );
      }
    }
    final last = [
      total ?? 0,
      if (total == null) ...found.keys,
    ].fold(0, (a, b) => a > b ? a : b);
    // The first episode still to come ends the list.
    final coming = [
      for (final episode in found.values)
        if (episode.airDate?.isAfter(now) ?? false) episode.number,
    ].fold(last + 1, (a, b) => a < b ? a : b);
    return [
      for (var number = 1; number <= last && number < coming; number++)
        found[number] ?? EpisodeInfo(number: number),
    ];
  }
}
