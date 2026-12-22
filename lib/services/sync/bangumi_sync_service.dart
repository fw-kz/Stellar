import 'package:flutter/foundation.dart';
import 'package:kazumi/modules/bangumi/bangumi_interest.dart';
import 'package:kazumi/utils/async_rate_limiter.dart';
import 'package:kazumi/services/storage/bangumi_interest_store.dart';
import 'package:kazumi/modules/collect/collect_sync_merger.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/modules/bangumi/sync_priority.dart';
import 'package:kazumi/request/apis/bangumi_api.dart';
import 'package:kazumi/request/core/network_exception.dart';
import 'package:kazumi/utils/async_serial_queue.dart';

class BangumiSyncService extends ChangeNotifier {
  String _username = '';
  String get username => initialized ? _username : '';

  String? _verifiedToken;
  bool get initialized =>
      _verifiedToken != null && _verifiedToken == _configuredToken;

  bool _isConnecting = false;
  bool get isConnecting => _isConnecting;

  String? _lastError;
  String? get lastError => _lastError;

  final _operations = AsyncSerialQueue();

  String get _configuredToken =>
      GStorage.getSetting(SettingsKeys.bangumiAccessToken).trim();

  BangumiSyncService._internal();
  static final BangumiSyncService _instance = BangumiSyncService._internal();
  factory BangumiSyncService() => _instance;

  @visibleForTesting
  void resetForTesting() {
    _verifiedToken = null;
    _username = '';
    _lastError = null;
    notifyListeners();
  }

  Future<void> ping() => _operations.run(_connectConfiguredToken);

  Future<void> setEnabled(bool enabled) {
    return _operations.run(() async {
      if (enabled) {
        await _connectConfiguredToken();
      }
      await GStorage.putSetting(SettingsKeys.bangumiSyncEnable, enabled);
      if (!enabled) {
        await BangumiInterestStore.instance.clear();
      }
      notifyListeners();
    });
  }

  Future<String> _validateToken(String token) async {
    if (token.isEmpty) {
      throw StateError('Connect a Bangumi account first');
    }
    final user = await BangumiApi.getCurrentUser(accessToken: token);
    final name = user?.username;
    if (name == null || name.trim().isEmpty) {
      throw const FormatException('The Bangumi account info is incomplete');
    }
    return name;
  }

  Future<void> _connectConfiguredToken() async {
    _isConnecting = true;
    _lastError = null;
    notifyListeners();
    try {
      final token = _configuredToken;
      final name = await _validateToken(token);
      await BangumiInterestStore.instance.setAccount(name);
      _verifiedToken = token;
      _username = name;
    } catch (e) {
      _verifiedToken = null;
      _username = '';
      _lastError = describeError(e);
      KazumiLogger().w('Bangumi: connection failed', error: e);
      rethrow;
    } finally {
      _isConnecting = false;
      notifyListeners();
    }
  }

  // Validate draft credentials before exposing them to other requests.
  Future<void> saveToken(String value) {
    return _operations.run(() async {
      final token = value.trim();
      _isConnecting = true;
      notifyListeners();
      try {
        final name = await _validateToken(token);
        await BangumiInterestStore.instance.setAccount(name,
            commit: () =>
                GStorage.putSetting(SettingsKeys.bangumiAccessToken, token));
        _verifiedToken = token;
        _username = name;
        _lastError = null;
      } catch (e) {
        if (token == _configuredToken) {
          _verifiedToken = null;
          _username = '';
          _lastError = describeError(e);
        }
        rethrow;
      } finally {
        _isConnecting = false;
        notifyListeners();
      }
    });
  }

  static String describeError(Object error) {
    if (error is NetworkException) {
      switch (error.statusCode) {
        case 401:
          return 'That access token is invalid or expired. Replace it under Bangumi account';
        case 403:
          return 'Bangumi refused access. Check the token or try later';
        case 429:
          return 'Too many Bangumi requests. Try again later';
      }
      if (error.statusCode != null) {
        return 'Bangumi request failed (HTTP ${error.statusCode}). Try again later';
      }
      return error.message;
    }
    if (error is FormatException || error is TypeError) {
      return 'Bangumi sent unexpected account info. Try again later';
    }
    if (error is StateError) return error.message.toString();
    return 'Bangumi action failed. Try again later';
  }

  Future<bool> syncCollectibleWhenIdle(int bangumiId, int localType) {
    return _operations.run(() async {
      if (!initialized) await _connectConfiguredToken();
      return BangumiApi.updateBangumiByType(
        bangumiId,
        localType,
      );
    });
  }

  Future<void> _applyLocalMutation(BangumiLocalMutation mutation) async {
    await GStorage.putCollectible(mutation.collectible);
    // Remote changes must also reach WebDAV's incremental change log.
    await GStorage.appendCollectChange(
      bangumiId: mutation.collectible.bangumiItem.id,
      action: mutation.changeAction,
      type: mutation.collectible.type,
    );
  }

  Future<void> syncCollectibles({
    void Function(String message, int current, int total)? onProgress,
  }) {
    return _operations.run(() async {
      try {
        if (!GStorage.getSetting(SettingsKeys.bangumiSyncEnable)) {
          throw StateError('Turn on Bangumi sync first');
        }
        await _connectConfiguredToken();
        onProgress?.call('Starting Bangumi sync', 0, 0);

        final priority = BangumiSyncPriority.fromValue(
          GStorage.getSetting(SettingsKeys.bangumiSyncPriority),
        );

        final interests = BangumiInterestStore.instance;
        final write = interests.begin();
        final session = interests.session;
        final cachedIds = GStorage.collectibles.values
            .where((entry) => entry.bangumiItem.type == 2 &&
                interests.get(entry.bangumiItem.id) != null)
            .map((entry) => entry.bangumiItem.id).toSet();
        final remoteCollection = await BangumiApi.getBangumiCollectibles(
          username: username,
          limit: 50,
          onProgress: onProgress,
        );

        final mergePlan = CollectSyncMerger.planBangumi(
          localCollectibles: GStorage.collectibles.values.toList(),
          remoteCollections: remoteCollection,
          priority: priority,
        );
        final totalOperations = mergePlan.totalOperations;

        int syncedCount = 0;
        if (mergePlan.localOnlyUploads.isNotEmpty) {
          onProgress?.call('Uploading new statuses', syncedCount, totalOperations);
          for (final upload in mergePlan.localOnlyUploads) {
            final updated = await BangumiApi.updateBangumiByType(
              upload.bangumiId,
              upload.type,
            );
            if (!updated) {
              onProgress?.call('Couldn\'t upload new statuses', syncedCount, totalOperations);
              throw Exception('Sync failed: couldn\'t upload title ${upload.bangumiId} to Bangumi');
            }
            syncedCount++;
            onProgress?.call('Uploading new statuses', syncedCount, totalOperations);
          }
        }

        if (mergePlan.remoteOnlyPuts.isNotEmpty) {
          onProgress?.call('Adding statuses missing here', syncedCount, totalOperations);
          for (final mutation in mergePlan.remoteOnlyPuts) {
            await _applyLocalMutation(mutation);
            syncedCount++;
            onProgress?.call('Adding statuses missing here', syncedCount, totalOperations);
          }
        }

        if (mergePlan.conflictUploads.isNotEmpty) {
          onProgress?.call(
              '${priority.label}: uploading conflicts', syncedCount, totalOperations);
          for (final upload in mergePlan.conflictUploads) {
            final updated = await BangumiApi.updateBangumiByType(
              upload.bangumiId,
              upload.type,
            );
            if (!updated) {
              throw Exception('Sync failed: couldn\'t upload title ${upload.bangumiId} to Bangumi');
            }
            syncedCount++;
            onProgress?.call(
                '${priority.label}: uploading conflicts', syncedCount, totalOperations);
          }
        }
        if (mergePlan.conflictLocalUpdates.isNotEmpty) {
          onProgress?.call(
              '${priority.label}: updating conflicts here', syncedCount, totalOperations);
          for (final mutation in mergePlan.conflictLocalUpdates) {
            await _applyLocalMutation(mutation);
            syncedCount++;
            onProgress?.call(
                '${priority.label}: updating conflicts here', syncedCount, totalOperations);
          }
        }
        final updates = <int, BangumiInterest?>{
          for (final remote in remoteCollection) remote.bangumiId: remote.interest,
        };
        final missing = cachedIds.difference(updates.keys.toSet()).toList();
        final limiter = AsyncRateLimiter(const Duration(milliseconds: 200));
        for (var i = 0; i < missing.length; i++) {
          if (!session.isActive) break;
          onProgress?.call('Checking your reviews', i, missing.length);
          await limiter.acquire();
          final item = await BangumiApi.getBangumiInfoByID(missing[i], personal: true);
          if (item != null) updates[missing[i]] = item.interest;
        }
        await write.commit(updates);
        onProgress?.call('Bangumi statuses and reviews synced', 1, 1);
      } catch (e) {
        KazumiLogger().e('Bangumi sync failed', error: e);
        rethrow;
      }
    });
  }
}
