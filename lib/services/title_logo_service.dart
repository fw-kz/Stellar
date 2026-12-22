import 'dart:async';
import 'dart:convert';
import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:kazumi/request/core/dio_factory.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/storage/storage.dart';

/// A show's title artwork on a transparent background.
class TitleLogoArt {
  const TitleLogoArt(this.url, {required this.english});

  final String url;

  /// English artwork needs no written title beside it.
  final bool english;
}

/// Finds title artwork for AniList shows.
///
/// ani.zip matches the AniList ID to IMDb and TheTVDB. Metahub, the artwork
/// service Stremio uses, usually has the English logo; TheTVDB's is often the
/// Japanese one, so it comes second.
class TitleLogoService {
  TitleLogoService._();

  static final TitleLogoService instance = TitleLogoService._();

  static const _maxSaved = 600;

  final Map<int, Future<TitleLogoArt?>> _lookups = {};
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

  /// Artwork found before, without waiting.
  TitleLogoArt? remembered(int id) => switch (_store['$id']) {
    final String value when value.length > 1 => TitleLogoArt(
      value.substring(1),
      english: value.startsWith('e'),
    ),
    _ => null,
  };

  Future<TitleLogoArt?> find(int id) {
    final known = remembered(id);
    if (known != null) return Future.value(known);
    return _lookups[id] ??= _find(id)
        .then((art) {
          if (art != null) _remember(id, art);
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
    final store = _store..['$id'] = '${art.english ? 'e' : 'o'}${art.url}';
    while (store.length > _maxSaved) {
      store.remove(store.keys.first);
    }
    unawaited(GStorage.putSetting(SettingsKeys.titleLogos, jsonEncode(store)));
  }

  Future<TitleLogoArt?> _find(int id) async {
    final Response<Map<String, dynamic>> response;
    try {
      response = await DioFactory.apiDio.get<Map<String, dynamic>>(
        'https://api.ani.zip/mappings',
        queryParameters: {'anilist_id': id},
        options: Options(
          responseType: ResponseType.json,
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) return null;
      rethrow;
    }
    for (final art in candidates(response.data ?? const {})) {
      if (await _usable(art.url)) return art;
    }
    return null;
  }

  @visibleForTesting
  static List<TitleLogoArt> candidates(Map<String, dynamic> data) {
    final mappings = data['mappings'];
    final imdb = mappings is Map ? mappings['imdb_id'] : null;
    final images = data['images'];
    return [
      if (imdb is String && RegExp(r'^tt\d+$').hasMatch(imdb))
        TitleLogoArt(
          'https://images.metahub.space/logo/medium/$imdb/img',
          english: true,
        ),
      if (images is List)
        for (final image in images.whereType<Map>())
          // Older entries are opaque icons filed under the same name.
          if (image['coverType'] == 'Clearlogo' &&
              '${image['url']}'.startsWith('https://') &&
              '${image['url']}'.contains('/clearlogo/'))
            TitleLogoArt('${image['url']}', english: false),
    ];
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
