import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';
import 'package:kazumi/request/apis/anilist_api.dart';
import 'package:kazumi/services/logging/logger.dart';

/// A row's shows: null while loading, empty when there are none.
class RowShows {
  List<BangumiItem>? items;
  bool failed = false;
}

/// Loads Discover's rows a few at a time as they are reached.
class DiscoverController extends ChangeNotifier {
  static const _batch = 4;
  static const _perRow = 18;
  static const _featured = 6;

  /// Fewer finished or started shows than this say little about taste.
  static const _enoughHistory = 3;
  static const _maxAge = Duration(hours: 2);

  DiscoverKind _kind = DiscoverKind.all;
  DiscoverKind get kind => _kind;

  double scrollOffset = 0;

  final Map<DiscoverKind, List<DiscoverRow>> _rows = {};
  final Map<DiscoverRow, RowShows> _shows = {};
  final Set<DiscoverRow> _loading = {};
  List<BangumiItem> _recommended = const [];
  List<int> _recommendedFor = const [];
  DateTime? _loadedAt;

  List<DiscoverRow> get rows =>
      _rows[_kind] ??= discoverRows(_kind, DateTime.now());

  RowShows showsOf(DiscoverRow row) => _shows[row] ??= RowShows();

  bool get failed => showsOf(rows.first).failed;

  void select(DiscoverKind kind) {
    _kind = _kind == kind ? DiscoverKind.all : kind;
    notifyListeners();
    ensure(rows.first);
  }

  /// Whether the big card shows picks made from what was watched.
  bool get personal => _picks.length >= 3;

  Iterable<BangumiItem> get _picks => _kind == DiscoverKind.fresh
      ? const []
      : _recommended.where((item) =>
          _kind.formats.isEmpty ||
          _kind.formats.contains(item.images['format']));

  List<BangumiItem> get featured => personal
      ? _picks.take(_featured).toList()
      : (showsOf(rows.first).items ?? const []).take(_featured).toList();

  /// Picks shows from the most recently [watched] ones.
  Future<void> recommend(List<int> watched) async {
    final ids = watched.toSet().take(8).toList();
    if (ids.length < _enoughHistory || listEquals(ids, _recommendedFor)) {
      return;
    }
    _recommendedFor = ids;
    try {
      final seen = watched.toSet();
      _recommended = [
        for (final item in await AniListApi.recommendations(ids))
          if (!seen.contains(item.id)) item,
      ];
      notifyListeners();
    } catch (e) {
      _recommendedFor = const [];
      KazumiLogger().w('Discover: no recommendations', error: e);
    }
  }

  /// Loads [row] and the few after it.
  Future<void> ensure(DiscoverRow row) async {
    final rows = this.rows;
    final start = rows.indexOf(row);
    if (start < 0 || _done(row)) return;
    final wanted = [
      for (final next in rows.skip(start).take(_batch))
        if (!_done(next)) next,
    ];
    await _load(wanted);
  }

  bool _done(DiscoverRow row) =>
      _loading.contains(row) || (_shows[row]?.items != null);

  Future<void> _load(List<DiscoverRow> wanted) async {
    _loading.addAll(wanted);
    try {
      final lists = await AniListApi.pages(
        [for (final row in wanted) row.query],
        perPage: _perRow,
      );
      for (final (i, row) in wanted.indexed) {
        showsOf(row)
          ..items = lists[i]
          ..failed = false;
      }
      _loadedAt ??= DateTime.now();
    } catch (e) {
      KazumiLogger().w('Discover: rows failed', error: e);
      for (final row in wanted) {
        showsOf(row).failed = true;
      }
    } finally {
      _loading.removeAll(wanted);
      notifyListeners();
    }
  }

  Future<void> retry(DiscoverRow row) {
    showsOf(row).failed = false;
    notifyListeners();
    return ensure(row);
  }

  /// Starts again when the lists are old. Shows stay up until replaced.
  void refreshIfOld() {
    final loadedAt = _loadedAt;
    if (loadedAt == null || DateTime.now().difference(loadedAt) < _maxAge) {
      return;
    }
    _loadedAt = null;
    _rows.clear();
    _shows.clear();
    _recommendedFor = const [];
    notifyListeners();
    ensure(rows.first);
  }
}
