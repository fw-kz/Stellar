import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/request/config/api_endpoints.dart';
import 'package:kazumi/services/storage/storage.dart';

/// The current choice shown in grey at the end of a settings row.
abstract final class SettingsSummary {
  static String theme() => switch (GStorage.getSetting(SettingsKeys.themeMode)) {
        'light' => 'Light',
        'dark' => 'Dark',
        _ => 'System',
      };

  static String sources() {
    final count = inject<PluginsController>().pluginList.length;
    return count == 0 ? 'None' : '$count';
  }

  static String library() =>
      GStorage.getSetting(SettingsKeys.defaultCollectLayout) == 'list'
          ? 'List'
          : 'Grid';

  static String parallelDownloads() =>
      '${GStorage.getSetting(SettingsKeys.downloadParallelEpisodes)} at once';

  static String sync() {
    final on = [
      if (GStorage.getSetting(SettingsKeys.webDavEnable)) 'WebDAV',
      if (GStorage.getSetting(SettingsKeys.bangumiSyncEnable)) 'Bangumi',
    ];
    return on.isEmpty ? 'Off' : on.join(', ');
  }

  static String? proxy() =>
      GStorage.getSetting(SettingsKeys.proxyEnable) ? 'Proxy on' : null;

  static String version() => ApiEndpoints.version;
}
