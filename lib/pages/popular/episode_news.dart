import 'package:flutter/foundation.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/collect/collect_module.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/repositories/collect_crud_repository.dart';
import 'package:kazumi/request/apis/anilist_api.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/services/system_service.dart';

class EpisodeNewsItem {
  const EpisodeNewsItem(this.show, this.airing);

  final BangumiItem show;
  final EpisodeAiring airing;
}

/// New and coming episodes of the shows in the library, behind the bell.
class EpisodeNews extends ChangeNotifier {
  EpisodeNews(this._library);

  final ICollectCrudRepository _library;

  static const _followed = {
    CollectType.watching,
    CollectType.planToWatch,
    CollectType.onHold,
  };
  static const _maxAge = Duration(minutes: 30);

  List<EpisodeNewsItem>? _items;
  DateTime? _loadedAt;
  bool _loading = false;
  bool failed = false;

  bool get loading => _loading && _items == null;

  List<EpisodeNewsItem> get aired => [
        for (final item in _items ?? const <EpisodeNewsItem>[])
          if (!item.airing.time.isAfter(DateTime.now())) item,
      ];

  /// Soonest first.
  List<EpisodeNewsItem> get upcoming => [
        for (final item in (_items ?? const <EpisodeNewsItem>[]).reversed)
          if (item.airing.time.isAfter(DateTime.now())) item,
      ];

  bool get hasNew {
    final seen = GStorage.getSetting(SettingsKeys.seenEpisodeNews);
    return aired.any(
        (item) => item.airing.time.millisecondsSinceEpoch ~/ 1000 > seen);
  }

  bool get alerts => GStorage.getSetting(SettingsKeys.episodeAlerts);

  /// Shows worth following: anything not finished with.
  @visibleForTesting
  static List<BangumiItem> followed(List<CollectedBangumi> library) => [
        for (final entry in library)
          if (_followed.contains(CollectType.fromValue(entry.type)))
            entry.bangumiItem,
      ];

  Future<void> refresh({bool force = false}) async {
    final loadedAt = _loadedAt;
    if (_loading ||
        (!force &&
            loadedAt != null &&
            DateTime.now().difference(loadedAt) < _maxAge)) {
      return;
    }
    _loading = true;
    final shows = {
      for (final show in followed(_library.getAllCollectibles())) show.id: show,
    };
    try {
      final now = DateTime.now();
      final airings = shows.isEmpty
          ? const <EpisodeAiring>[]
          : await AniListApi.airings(
              shows.keys.toList(),
              from: now.subtract(const Duration(days: 14)),
              to: now.add(const Duration(days: 10)),
            );
      _items = [
        for (final airing in airings)
          if (shows[airing.showId] case final show?)
            EpisodeNewsItem(show, airing),
      ];
      _loadedAt = now;
      failed = false;
      if (alerts) await _schedule();
    } catch (e) {
      failed = _items == null;
      KazumiLogger().w('EpisodeNews: refresh failed', error: e);
    } finally {
      _loading = false;
      notifyListeners();
    }
  }

  Future<void> markSeen() async {
    await GStorage.putSetting(SettingsKeys.seenEpisodeNews,
        DateTime.now().millisecondsSinceEpoch ~/ 1000);
    notifyListeners();
  }

  /// False when the phone refuses to allow alerts.
  Future<bool> setAlerts(bool on) async {
    if (on && !await SystemService.allowAlerts()) return false;
    await GStorage.putSetting(SettingsKeys.episodeAlerts, on);
    if (on) {
      await _schedule();
    } else {
      await SystemService.scheduleAlerts(const []);
    }
    notifyListeners();
    return true;
  }

  Future<void> _schedule() => SystemService.scheduleAlerts([
        for (final item in upcoming)
          EpisodeAlert(
            id: '${item.airing.showId}-${item.airing.episode}',
            title: item.show.nameCn,
            body: 'Episode ${item.airing.episode} is out in Japan',
            time: item.airing.time,
          ),
      ]);
}
