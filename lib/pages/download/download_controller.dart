import 'dart:async';
import 'package:kazumi/modules/download/download_module.dart';
import 'package:kazumi/plugins/plugins.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/repositories/download_repository.dart';
import 'package:kazumi/services/download/download_manager.dart';
import 'package:kazumi/utils/episode_url.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/services/video_source/services.dart';
import 'package:mobx/mobx.dart';
import 'package:path/path.dart' as path;

part 'download_controller.g.dart';

class DownloadController = _DownloadController with _$DownloadController;

abstract class _DownloadController with Store {
  _DownloadController(
    this._repository,
    this._downloadManager,
    this._pluginsController,
  );

  final IDownloadRepository _repository;
  final IDownloadManager _downloadManager;
  final PluginsController _pluginsController;
  final _resolverPool = VideoSourceResolverPool();

  @observable
  ObservableList<DownloadRecord> records = ObservableList<DownloadRecord>();
  final ObservableList<String> recordKeys = ObservableList<String>();
  final ObservableMap<String, DownloadRecord> recordByKey =
      ObservableMap<String, DownloadRecord>();

  final List<_ResolveRequest> _resolveQueue = [];
  final Map<String, VideoSourceResolverLease> _activeResolveLeases = {};

  Future<void> init() async {
    _replaceRecords(_repository.getAllRecords());

    // Reset any incomplete states to 'paused' on startup
    // This includes 'pending' because the in-memory queue is lost on restart
    var resetIncompleteRecords = false;
    for (final record in records) {
      bool changed = false;
      for (final entry in record.episodes.entries) {
        if (entry.value.status == DownloadStatus.downloading ||
            entry.value.status == DownloadStatus.resolving ||
            entry.value.status == DownloadStatus.pending) {
          entry.value.status = DownloadStatus.paused;
          changed = true;
        }
      }
      if (changed) {
        resetIncompleteRecords = true;
        await _repository.putRecord(record);
      }
    }
    if (resetIncompleteRecords) {
      _replaceRecords(_repository.getAllRecords());
    }

    _downloadManager.onProgress = _onDownloadProgress;
  }

  final Map<String, double> _speeds = {};
  DateTime _lastUiUpdateTime = DateTime.now();
  static const _uiUpdateInterval = Duration(milliseconds: 500);

  void _onDownloadProgress(String recordKey, int episodeNumber,
      DownloadEpisode episode, double speed) {
    final record = _repository.getRecord(recordKey);
    if (record == null || !record.episodes.containsKey(episodeNumber)) {
      return;
    }
    _repository.updateEpisode(recordKey, episodeNumber, episode);

    final key = '${recordKey}_$episodeNumber';

    final isFinalState = episode.status == DownloadStatus.completed ||
        episode.status == DownloadStatus.failed ||
        episode.status == DownloadStatus.paused;
    if (isFinalState) {
      _speeds.remove(key);
    } else {
      _speeds[key] = speed;
    }

    final now = DateTime.now();
    if (isFinalState ||
        now.difference(_lastUiUpdateTime) >= _uiUpdateInterval) {
      _lastUiUpdateTime = now;
      _refreshRecord(recordKey);
    }
  }

  double getSpeed(int bangumiId, String pluginName, int episodeNumber) {
    final key = '${pluginName}_${bangumiId}_$episodeNumber';
    return _speeds[key] ?? 0.0;
  }

  @action
  void refreshRecords() {
    _replaceRecords(_repository.getAllRecords());
  }

  void _replaceRecords(List<DownloadRecord> nextRecords) {
    runInAction(() {
      records
        ..clear()
        ..addAll(nextRecords.map(_cloneRecord));

      recordKeys
        ..clear()
        ..addAll(nextRecords.map((record) => record.key));

      recordByKey
        ..clear()
        ..addEntries(nextRecords.map(
          (record) => MapEntry(record.key, _cloneRecord(record)),
        ));
    });
  }

  void _refreshRecord(String recordKey) {
    final record = _repository.getRecord(recordKey);
    runInAction(() {
      if (record == null || record.episodes.isEmpty) {
        recordByKey.remove(recordKey);
        recordKeys.remove(recordKey);
        records.removeWhere((item) => item.key == recordKey);
        return;
      }

      final snapshot = _cloneRecord(record);
      recordByKey[recordKey] = snapshot;
      final keyIndex = recordKeys.indexOf(recordKey);
      if (keyIndex == -1) {
        recordKeys.add(recordKey);
      }

      final recordIndex = records.indexWhere((item) => item.key == recordKey);
      if (recordIndex == -1) {
        records.add(_cloneRecord(record));
      } else {
        records[recordIndex] = _cloneRecord(record);
      }
    });
  }

  DownloadRecord? getRecordSnapshot(String recordKey) => recordByKey[recordKey];

  DownloadRecord _cloneRecord(DownloadRecord record) {
    return DownloadRecord(
      record.bangumiId,
      record.bangumiName,
      record.bangumiCover,
      record.pluginName,
      record.episodes.map(
        (episodeNumber, episode) => MapEntry(
          episodeNumber,
          _cloneEpisode(episode),
        ),
      ),
      record.createdAt,
    );
  }

  DownloadEpisode _cloneEpisode(DownloadEpisode episode) {
    return DownloadEpisode(
      episode.episodeNumber,
      episode.episodeName,
      episode.road,
      episode.status,
      episode.progressPercent,
      episode.totalSegments,
      episode.downloadedSegments,
      episode.localM3u8Path,
      episode.downloadDirectory,
      episode.networkM3u8Url,
      episode.completedAt,
      episode.errorMessage,
      episode.totalBytes,
      episode.episodePageUrl,
    );
  }

  Plugin? _findPlugin(String pluginName) {
    for (final plugin in _pluginsController.pluginList) {
      if (plugin.name == pluginName) return plugin;
    }
    return null;
  }

  DownloadRecord? getRecord(int bangumiId, String pluginName) {
    return _repository.getRecordByBangumiId(bangumiId, pluginName);
  }

  DownloadEpisode? getEpisode(
      int bangumiId, String pluginName, int episodeNumber) {
    return _repository.getEpisode(bangumiId, pluginName, episodeNumber);
  }

  DownloadEpisode? getEpisodeByUrl(
      int bangumiId, String pluginName, String episodePageUrl) {
    return _repository.getEpisodeByUrl(bangumiId, pluginName, episodePageUrl);
  }

  String? getLocalVideoPath(
      int bangumiId, String pluginName, int episodeNumber) {
    final episode =
        _repository.getEpisode(bangumiId, pluginName, episodeNumber);
    return _downloadManager.getLocalVideoPath(episode);
  }

  List<DownloadEpisode> getCompletedEpisodes(int bangumiId, String pluginName) {
    return _repository.getCompletedEpisodes(bangumiId, pluginName);
  }

  Future<void> startDownload({
    required int bangumiId,
    required String bangumiName,
    required String bangumiCover,
    required String pluginName,
    required int episodeNumber,
    required String episodeName,
    required int road,
    required String episodePageUrl,
  }) async {
    final recordKey = '${pluginName}_$bangumiId';

    final record = _repository.getRecord(recordKey) ??
        DownloadRecord(
          bangumiId,
          bangumiName,
          bangumiCover,
          pluginName,
          {},
          DateTime.now(),
        );

    if (episodePageUrl.isNotEmpty) {
      final urlKey = episodeUrlKey(episodePageUrl);
      for (final entry in record.episodes.entries) {
        if (episodeUrlKey(entry.value.episodePageUrl) == urlKey) {
          KazumiLogger().i(
              'DownloadController: episode URL already exists at position ${entry.key}, skipping');
          return;
        }
      }
    }

    final episode = DownloadEpisode(
      episodeNumber,
      episodeName,
      road,
      DownloadStatus.resolving,
      0.0,
      0,
      0,
      '',
      '',
      '',
      null,
      '',
      0,
      episodePageUrl,
    );

    record.episodes[episodeNumber] = episode;
    await _repository.putRecord(record);
    refreshRecords();

    _resolveQueue.add(_ResolveRequest(
      recordKey: recordKey,
      bangumiId: bangumiId,
      pluginName: pluginName,
      episodeNumber: episodeNumber,
      episodePageUrl: episodePageUrl,
    ));
    _processResolveQueue();
  }

  void _processResolveQueue() {
    if (_resolveQueue.isEmpty) return;

    _resolverPool.resize(
      GStorage.getSetting(SettingsKeys.downloadParallelEpisodes),
    );

    var index = 0;
    while (index < _resolveQueue.length) {
      final request = _resolveQueue[index];
      final key = _resolveTaskKey(request.recordKey, request.episodeNumber);

      if (_activeResolveLeases.containsKey(key)) {
        index++;
        continue;
      }

      final lease = _resolverPool.tryAcquire(key);
      if (lease == null) return;

      _resolveQueue.removeAt(index);
      _activeResolveLeases[key] = lease;
      unawaited(_resolveAndEnqueue(request, lease));
    }
  }

  Future<void> _resolveAndEnqueue(
      _ResolveRequest request, VideoSourceResolverLease lease) async {
    final key = _resolveTaskKey(request.recordKey, request.episodeNumber);
    var wasCancelled = false;

    try {
      final plugin = _findPlugin(request.pluginName);
      if (plugin == null) {
        _failEpisode(request.recordKey, request.episodeNumber,
            'Source ${request.pluginName} not found');
        return;
      }

      final record = _repository.getRecord(request.recordKey);
      if (record == null) return;
      final episode = record.episodes[request.episodeNumber];
      if (episode == null) return;

      if (episode.status != DownloadStatus.resolving) return;

      final fullUrl = plugin.buildFullUrl(request.episodePageUrl);

      KazumiLogger().i(
          'DownloadController: resolving video URL for episode ${request.episodeNumber} from $fullUrl');

      String? m3u8Url;
      try {
        if (lease.isCancelled) {
          throw const VideoSourceCancelledException();
        }
        final source = await lease.resolve(
          fullUrl,
          useLegacyParser: plugin.useLegacyParser,
          timeout: const Duration(seconds: 30),
        );
        m3u8Url = source.url;
      } on VideoSourceTimeoutException {
        if (lease.isCancelled) {
          wasCancelled = true;
        } else {
          KazumiLogger().w('DownloadController: WebView resolution timed out');
        }
      } on VideoSourceCancelledException {
        wasCancelled = true;
        KazumiLogger().i('DownloadController: WebView resolution cancelled');
      } catch (e) {
        if (lease.isCancelled) {
          wasCancelled = true;
        } else {
          lease.retire();
          KazumiLogger()
              .e('DownloadController: WebView resolution failed', error: e);
        }
      }

      if (wasCancelled || lease.isCancelled) {
        return;
      }

      if (m3u8Url == null || m3u8Url.isEmpty) {
        _failEpisode(request.recordKey, request.episodeNumber, 'Timed out finding the video');
        return;
      }

      KazumiLogger().i(
          'DownloadController: resolved M3U8 URL for episode ${request.episodeNumber}: $m3u8Url');

      final freshRecord = _repository.getRecord(request.recordKey);
      if (freshRecord == null) return;
      final freshEpisode = freshRecord.episodes[request.episodeNumber];
      if (freshEpisode == null) return;

      if (freshEpisode.status != DownloadStatus.resolving) return;

      // Local sniffed playlists are single-use, so retries resolve again.
      freshEpisode.networkM3u8Url = path.isAbsolute(m3u8Url) ? '' : m3u8Url;
      freshEpisode.status = DownloadStatus.downloading;
      await _repository.updateEpisode(
          request.recordKey, request.episodeNumber, freshEpisode);
      _refreshRecord(request.recordKey);


      final httpHeaders = plugin.buildHttpHeaders();
      bool adBlockerEnabled =
          _repository.getForceAdBlocker() || plugin.adBlocker;

      await _downloadManager.enqueue(DownloadRequest(
        recordKey: request.recordKey,
        bangumiId: request.bangumiId,
        pluginName: request.pluginName,
        episodeNumber: request.episodeNumber,
        m3u8Url: m3u8Url,
        httpHeaders: httpHeaders,
        adBlockerEnabled: adBlockerEnabled,
        episode: freshEpisode,
      ));
    } finally {
      _releaseResolveLease(key, lease);
    }
  }

  void _releaseResolveLease(String key, VideoSourceResolverLease lease) {
    if (_activeResolveLeases[key] == lease) {
      _activeResolveLeases.remove(key);
    }
    _resolverPool.release(lease);
    _processResolveQueue();
  }

  String _resolveTaskKey(String recordKey, int episodeNumber) =>
      '${recordKey.length}:$recordKey:$episodeNumber';

  bool _resolveTaskKeyBelongsToRecord(String key, String recordKey) =>
      key.startsWith('${recordKey.length}:$recordKey:');

  void _cancelResolve(String recordKey, int episodeNumber) {
    final key = _resolveTaskKey(recordKey, episodeNumber);
    _resolveQueue.removeWhere(
        (r) => r.recordKey == recordKey && r.episodeNumber == episodeNumber);
    _activeResolveLeases.remove(key)?.cancel();
    _resolverPool.cancel(key);
  }

  void _cancelResolveRecord(String recordKey) {
    _resolveQueue.removeWhere((r) => r.recordKey == recordKey);
    final activeKeys = _activeResolveLeases.keys
        .where((key) => _resolveTaskKeyBelongsToRecord(key, recordKey))
        .toList();
    for (final key in activeKeys) {
      _activeResolveLeases.remove(key)?.cancel();
      _resolverPool.cancel(key);
    }
  }

  void _cancelAllResolves() {
    _resolveQueue.clear();
    for (final lease in _activeResolveLeases.values.toList()) {
      lease.cancel();
    }
    _activeResolveLeases.clear();
    _resolverPool.cancelAll();
  }

  void _failEpisode(String recordKey, int episodeNumber, String message) {
    final record = _repository.getRecord(recordKey);
    if (record == null) return;
    final episode = record.episodes[episodeNumber];
    if (episode == null) return;
    episode.status = DownloadStatus.failed;
    episode.errorMessage = message;
    _repository.updateEpisode(recordKey, episodeNumber, episode);
    _refreshRecord(recordKey);
    KazumiLogger()
        .w('DownloadController: episode $episodeNumber failed: $message');
  }

  Future<void> pauseDownload(
      int bangumiId, String pluginName, int episodeNumber) async {
    final recordKey = '${pluginName}_$bangumiId';
    _downloadManager.pause(recordKey, episodeNumber);
    _cancelResolve(recordKey, episodeNumber);

    final record = _repository.getRecord(recordKey);
    if (record != null) {
      final episode = record.episodes[episodeNumber];
      if (episode != null) {
        episode.status = DownloadStatus.paused;
        await _repository.updateEpisode(recordKey, episodeNumber, episode);
        _refreshRecord(recordKey);
        }
    }
  }

  Future<void> pauseAllDownloads() async {
    KazumiLogger().i('DownloadController: pausing all downloads');

    _cancelAllResolves();

    for (final record in records) {
      for (final entry in record.episodes.entries) {
        final episode = entry.value;
        if (episode.status == DownloadStatus.downloading ||
            episode.status == DownloadStatus.resolving ||
            episode.status == DownloadStatus.pending) {
          final recordKey = '${record.pluginName}_${record.bangumiId}';
          _downloadManager.pause(recordKey, entry.key);
          episode.status = DownloadStatus.paused;
          await _repository.updateEpisode(recordKey, entry.key, episode);
        }
      }
    }

    refreshRecords();
  }

  Future<void> retryDownload({
    required int bangumiId,
    required String pluginName,
    required int episodeNumber,
  }) async {
    final recordKey = '${pluginName}_$bangumiId';
    final record = _repository.getRecord(recordKey);
    if (record == null) return;
    final episode = record.episodes[episodeNumber];
    if (episode == null) return;

    final plugin = _findPlugin(pluginName);
    if (plugin == null) {
      _failEpisode(recordKey, episodeNumber, 'Source $pluginName not found');
      return;
    }

    if (episode.networkM3u8Url.isNotEmpty) {
      episode.status = DownloadStatus.downloading;
      episode.errorMessage = '';
      episode.progressPercent = 0.0;
      episode.downloadedSegments = 0;
      await _repository.updateEpisode(recordKey, episodeNumber, episode);
      _refreshRecord(recordKey);


      final httpHeaders = plugin.buildHttpHeaders();
      bool adBlockerEnabled =
          _repository.getForceAdBlocker() || plugin.adBlocker;

      await _downloadManager.enqueue(DownloadRequest(
        recordKey: recordKey,
        bangumiId: bangumiId,
        pluginName: pluginName,
        episodeNumber: episodeNumber,
        m3u8Url: episode.networkM3u8Url,
        httpHeaders: httpHeaders,
        adBlockerEnabled: adBlockerEnabled,
        episode: episode,
      ));
    } else {
      _cancelResolve(recordKey, episodeNumber);
      episode.status = DownloadStatus.resolving;
      episode.errorMessage = '';
      episode.progressPercent = 0.0;
      episode.downloadedSegments = 0;
      await _repository.updateEpisode(recordKey, episodeNumber, episode);
      _refreshRecord(recordKey);

      _resolveQueue.add(_ResolveRequest(
        recordKey: recordKey,
        bangumiId: bangumiId,
        pluginName: pluginName,
        episodeNumber: episodeNumber,
        episodePageUrl: episode.episodePageUrl,
      ));
      _processResolveQueue();
    }
  }

  Future<void> deleteRecord(int bangumiId, String pluginName) async {
    final recordKey = '${pluginName}_$bangumiId';
    final record = _repository.getRecord(recordKey);
    final episodes = <int, DownloadEpisode>{...?record?.episodes};
    _cancelResolveRecord(recordKey);
    await _stopEpisodes(recordKey, episodes);
    try {
      await _downloadManager.deleteRecordFiles(
        bangumiId,
        pluginName,
        record: record,
      );
      await _repository.deleteRecord(recordKey);
    } finally {
      _refreshRecord(recordKey);
    }
  }

  Future<void> deleteEpisode(
      int bangumiId, String pluginName, int episodeNumber) async {
    final recordKey = '${pluginName}_$bangumiId';
    final episode =
        _repository.getEpisode(bangumiId, pluginName, episodeNumber);
    _cancelResolve(recordKey, episodeNumber);
    await _stopEpisodes(recordKey, {episodeNumber: ?episode});
    try {
      await _downloadManager.deleteEpisodeFiles(
        bangumiId,
        pluginName,
        episodeNumber,
        episode: episode,
      );
      await _repository.deleteEpisode(recordKey, episodeNumber);
    } finally {
      _refreshRecord(recordKey);
    }
  }

  /// Stops downloads before their files are deleted. Active episodes are
  /// persisted as paused first, so a failed deletion leaves them resumable.
  Future<void> _stopEpisodes(
      String recordKey, Map<int, DownloadEpisode> episodes) async {
    for (final episodeNumber in episodes.keys) {
      _downloadManager.cancel(recordKey, episodeNumber);
      _speeds.remove('${recordKey}_$episodeNumber');
    }
    for (final entry in episodes.entries) {
      final episode = entry.value;
      if (episode.status == DownloadStatus.downloading ||
          episode.status == DownloadStatus.resolving ||
          episode.status == DownloadStatus.pending) {
        episode.status = DownloadStatus.paused;
        await _repository.updateEpisode(recordKey, entry.key, episode);
      }
    }
  }

  Future<void> priorityDownload({
    required int bangumiId,
    required String pluginName,
    required int episodeNumber,
  }) async {
    final recordKey = '${pluginName}_$bangumiId';
    final record = _repository.getRecord(recordKey);
    if (record == null) return;
    final episode = record.episodes[episodeNumber];
    if (episode == null) return;

    final plugin = _findPlugin(pluginName);
    if (plugin == null) {
      _failEpisode(recordKey, episodeNumber, 'Source $pluginName not found');
      return;
    }

    _cancelResolve(recordKey, episodeNumber);

    if (episode.networkM3u8Url.isNotEmpty) {
      episode.status = DownloadStatus.downloading;
      episode.errorMessage = '';
      await _repository.updateEpisode(recordKey, episodeNumber, episode);
      _refreshRecord(recordKey);


      final httpHeaders = plugin.buildHttpHeaders();
      bool adBlockerEnabled =
          _repository.getForceAdBlocker() || plugin.adBlocker;

      await _downloadManager.enqueuePriority(DownloadRequest(
        recordKey: recordKey,
        bangumiId: bangumiId,
        pluginName: pluginName,
        episodeNumber: episodeNumber,
        m3u8Url: episode.networkM3u8Url,
        httpHeaders: httpHeaders,
        adBlockerEnabled: adBlockerEnabled,
        episode: episode,
      ));
    } else {
      episode.status = DownloadStatus.resolving;
      episode.errorMessage = '';
      await _repository.updateEpisode(recordKey, episodeNumber, episode);
      _refreshRecord(recordKey);

      _resolveQueue.insert(
          0,
          _ResolveRequest(
            recordKey: recordKey,
            bangumiId: bangumiId,
            pluginName: pluginName,
            episodeNumber: episodeNumber,
            episodePageUrl: episode.episodePageUrl,
          ));
      _processResolveQueue();
    }
  }

  Future<void> resumeAllDownloads(int bangumiId, String pluginName) async {
    final recordKey = '${pluginName}_$bangumiId';
    final record = _repository.getRecord(recordKey);
    if (record == null) return;

    final incompleteEpisodes = record.episodes.entries
        .where((e) =>
            e.value.status == DownloadStatus.paused ||
            e.value.status == DownloadStatus.failed ||
            e.value.status == DownloadStatus.pending)
        .toList()
      ..sort((a, b) => a.key.compareTo(b.key));

    for (final entry in incompleteEpisodes) {
      await retryDownload(
        bangumiId: bangumiId,
        pluginName: pluginName,
        episodeNumber: entry.key,
      );
    }

    if (incompleteEpisodes.isNotEmpty) {
      KazumiLogger().i(
        'DownloadController: resumed ${incompleteEpisodes.length} downloads for $recordKey',
      );
    }
  }

  int completedCount(DownloadRecord record) {
    return record.episodes.values
        .where((e) => e.status == DownloadStatus.completed)
        .length;
  }
}

class _ResolveRequest {
  final String recordKey;
  final int bangumiId;
  final String pluginName;
  final int episodeNumber;
  final String episodePageUrl;

  _ResolveRequest({
    required this.recordKey,
    required this.bangumiId,
    required this.pluginName,
    required this.episodeNumber,
    required this.episodePageUrl,
  });
}
