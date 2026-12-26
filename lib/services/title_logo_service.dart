import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/request/core/dio_factory.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/show_details_service.dart';
import 'package:kazumi/services/storage/storage.dart';

/// A show's title artwork on a transparent background.
class TitleLogoArt {
  const TitleLogoArt(this.url);

  final String url;
}

/// Finds English title artwork for AniList shows.
///
/// The pictures come from Metahub, the artwork service Stremio uses, which
/// files them under IMDb IDs. ani.zip knows the ID of many shows; the rest,
/// mostly later seasons, are looked up by name in Stremio's catalogue.
class TitleLogoService {
  TitleLogoService._();

  static final TitleLogoService instance = TitleLogoService._();

  static const _maxSaved = 600;

  final Map<int, Future<TitleLogoArt?>> _lookups = {};

  /// Shows that turned out to have none.
  final Set<int> _without = {};
  Map<String, dynamic>? _saved;

  Map<String, dynamic> get _store {
    if (_saved case final saved?) return saved;
    try {
      final raw = GStorage.getSetting(SettingsKeys.titleLogos);
      return _saved = raw.isEmpty
          ? {}
          : Map<String, dynamic>.from(jsonDecode(raw) as Map);
    } catch (_) {
      return _saved = {};
    }
  }

  /// The outcome of an earlier search, without waiting. Null when there
  /// hasn't been one.
  ({TitleLogoArt? art})? remembered(int id) => switch (_store['$id']) {
    // Earlier versions also kept Japanese artwork, marked "o".
    final String value when value.startsWith('e') && value.length > 1 => (
      art: TitleLogoArt(value.substring(1)),
    ),
    _ => _without.contains(id) ? (art: null) : null,
  };

  Future<TitleLogoArt?> find(BangumiItem item) {
    final id = item.id;
    final known = remembered(id);
    if (known != null) return Future.value(known.art);
    return _lookups[id] ??= _find(item)
        .then((art) {
          art == null ? _without.add(id) : _remember(id, art);
          return art;
        })
        .catchError((Object error) {
          // Not kept, so the next visit tries again.
          _lookups.remove(id);
          KazumiLogger().w('TitleLogo: lookup failed for $id', error: error);
          return null;
        });
  }

  void _remember(int id, TitleLogoArt art) {
    final store = _store..['$id'] = 'e${art.url}';
    while (store.length > _maxSaved) {
      store.remove(store.keys.first);
    }
    unawaited(GStorage.putSetting(SettingsKeys.titleLogos, jsonEncode(store)));
  }

  Future<TitleLogoArt?> _find(BangumiItem item) async {
    final tried = <String>{};
    Future<TitleLogoArt?> check(String? imdb) async {
      if (imdb == null || !tried.add(imdb)) return null;
      final art =
          TitleLogoArt('https://images.metahub.space/logo/medium/$imdb/img');
      return await _usable(art.url) ? art : null;
    }

    Object? problem;
    try {
      final known = await check(
          imdbId((await ShowDetailsService.lookup(item.id))['mappings']));
      if (known != null) return known;
    } catch (e) {
      problem = e;
    }
    final film = item.images['format'] == 'MOVIE';
    final year = int.tryParse(item.airDate.split('-').first);
    for (final name in searchNames([item.nameCn, ...item.alias])) {
      final response = await DioFactory.apiDio.get<Map<String, dynamic>>(
        'https://v3-cinemeta.strem.io/catalog/${film ? 'movie' : 'series'}'
        '/top/search=${Uri.encodeComponent(name)}.json',
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      final art = await check(match(response.data?['metas'], name, year));
      if (art != null) return art;
    }
    // Finding nothing because a site was down isn't an answer worth keeping.
    if (problem != null) throw problem;
    return null;
  }

  @visibleForTesting
  static String? imdbId(Object? mappings) {
    final id = mappings is Map ? mappings['imdb_id'] : null;
    return id is String && RegExp(r'^tt\d+$').hasMatch(id) ? id : null;
  }

  /// The names to look a show up by: its English and romanised titles, then
  /// the same without "Season 2" and the like, then the part before a colon.
  @visibleForTesting
  static List<String> searchNames(List<String> titles) {
    final latin = [
      for (final title in titles)
        if (RegExp(r'^[\x20-\x7E\u00C0-\u024F\u2010-\u2026\u00D7]+$')
            .hasMatch(title))
          title.trim(),
    ].take(2).toList();
    final names = <String>{
      for (final title in latin) title,
      for (final title in latin) withoutSeason(title),
      for (final title in latin)
        if (title.contains(':')) withoutSeason(title.split(':').first),
    };
    return names.where((name) => name.length > 1).take(5).toList();
  }

  @visibleForTesting
  static String withoutSeason(String title) => title
      .replaceAll(
        RegExp(
          r'[\s:\-–]*\b((the\s+)?final\s+season|season\s+\d+|'
          r'\d+(st|nd|rd|th)\s+season|part\s+\d+|cour\s+\d+|'
          r'(ii|iii|iv)$).*$',
          caseSensitive: false,
        ),
        '',
      )
      .trim();

  /// The entry with exactly this name that began nearest to [year], so an
  /// anime isn't given a live-action remake's title.
  @visibleForTesting
  static String? match(Object? metas, String name, int? year) {
    if (metas is! List) return null;
    String plain(Object? value) => '${value ?? ''}'
        .toLowerCase()
        .replaceAll('&', 'and')
        .replaceAll(RegExp(r'[^a-z0-9]+'), '');
    final wanted = plain(name);
    if (wanted.isEmpty) return null;
    (String, int)? best;
    for (final meta in metas.whereType<Map>()) {
      final id = imdbId({'imdb_id': meta['imdb_id'] ?? meta['id']});
      if (id == null || plain(meta['name']) != wanted) continue;
      final began = int.tryParse(
          RegExp(r'\d{4}').stringMatch('${meta['releaseInfo'] ?? ''}') ?? '');
      // A later season may be years after the entry's start, never before it.
      if (year != null && began != null && began > year + 1) continue;
      final gap = year == null || began == null ? 1000 : (year - began).abs();
      if (best == null || gap < best.$2) best = (id, gap);
    }
    return best?.$1;
  }

  /// Loads the picture and rejects near-black artwork, which would vanish
  /// against the page.
  Future<bool> _usable(String url) async {
    final done = Completer<ui.Image?>();
    final stream = ResizeImage(
      CachedNetworkImageProvider(url),
      width: 80,
    ).resolve(ImageConfiguration.empty);
    final listener = ImageStreamListener(
      (info, _) =>
          done.isCompleted ? info.dispose() : done.complete(info.image),
      onError: (_, _) {
        if (!done.isCompleted) done.complete(null);
      },
    );
    stream.addListener(listener);
    try {
      final image = await done.future.timeout(const Duration(seconds: 10));
      if (image == null) return false;
      final data = await image.toByteData();
      return data != null && isLegibleOnBlack(data.buffer.asUint8List());
    } on TimeoutException {
      return false;
    } finally {
      stream.removeListener(listener);
    }
  }

  /// Whether enough of the visible pixels (RGBA) are brighter than black.
  @visibleForTesting
  static bool isLegibleOnBlack(List<int> rgba) {
    var visible = 0, bright = 0;
    for (var i = 0; i + 3 < rgba.length; i += 4) {
      if (rgba[i + 3] < 128) continue;
      visible++;
      final strongest = [
        rgba[i],
        rgba[i + 1],
        rgba[i + 2],
      ].reduce((a, b) => a > b ? a : b);
      if (strongest > 90) bright++;
    }
    return visible > 0 && bright / visible > 0.12;
  }
}
