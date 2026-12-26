import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';
import 'package:kazumi/request/apis/anilist_api.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/storage/storage.dart';

/// A picture for each genre on the Search page: the cover of a well-known show,
/// a different one every time. They are looked up about once a month and kept,
/// so that the page is complete as soon as it opens.
class BrowseArt extends ChangeNotifier {
  static const _lifetime = Duration(days: 30);

  Map<String, ShowCover> _covers = const {};
  DateTime? _from;
  bool _restored = false;
  bool _loading = false;

  ShowCover? operator [](String genre) => _covers[genre];

  Future<void> load() async {
    if (!_restored) _restore();
    final from = _from;
    if (_loading ||
        from != null && DateTime.now().difference(from) < _lifetime) {
      return;
    }
    _loading = true;
    try {
      _covers = choose(await AniListApi.covers([
        for (final genre in discoverGenres)
          DiscoverRow.genre(genre, DiscoverKind.all).query,
      ]));
      _from = DateTime.now();
      await _save();
      notifyListeners();
    } catch (e) {
      KazumiLogger().w('Search: no pictures for the genres', error: e);
    } finally {
      _loading = false;
    }
  }

  /// The best-known shows lead several genres, but each is shown only once.
  @visibleForTesting
  static Map<String, ShowCover> choose(List<List<ShowCover>> lists) {
    final used = <int>{};
    return {
      for (final (i, genre) in discoverGenres.indexed)
        genre: ?lists[i].where((cover) => used.add(cover.showId)).firstOrNull,
    };
  }

  Future<void> _save() => GStorage.putSetting(
        SettingsKeys.browseArt,
        jsonEncode({
          'from': _from!.millisecondsSinceEpoch,
          'covers': {
            for (final MapEntry(key: genre, value: cover) in _covers.entries)
              genre: [cover.showId, cover.url, cover.color],
          },
        }),
      );

  void _restore() {
    _restored = true;
    final stored = GStorage.getSetting(SettingsKeys.browseArt);
    if (stored.isEmpty) return;
    try {
      if (jsonDecode(stored)
          case {'from': final int from, 'covers': final Map covers}) {
        _covers = {
          for (final MapEntry(key: genre, value: cover) in covers.entries)
            if (cover case [final int id, final String url, final String color])
              '$genre': ShowCover(id, url, color),
        };
        _from = DateTime.fromMillisecondsSinceEpoch(from);
      }
    } on FormatException {
      // They are looked up again.
    }
  }
}
