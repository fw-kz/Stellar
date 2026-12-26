import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/services/sync/bangumi_sync_service.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class SyncSettingsPage extends StatefulWidget {
  const SyncSettingsPage({super.key});

  @override
  State<SyncSettingsPage> createState() => _SyncSettingsPageState();
}

class _SyncSettingsPageState extends State<SyncSettingsPage> {
  Future<void> _open(String route) async {
    await context.pushNamed(route);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => SettingsDetailScaffold(
        large: true,
        title: const Text('Sync'),
        body: ListenableBuilder(
          listenable: BangumiSyncService(),
          builder: (context, _) {
            final hasServer =
                GStorage.getSetting(SettingsKeys.webDavURL).trim().isNotEmpty;
            final webDavEnabled =
                GStorage.getSetting(SettingsKeys.webDavEnable);
            final hasSyncContent =
                GStorage.getSetting(SettingsKeys.webDavEnableHistory) ||
                    GStorage.getSetting(SettingsKeys.webDavEnableCollect);
            final status = !hasServer
                ? 'Not set up'
                : !webDavEnabled
                    ? 'Off'
                    : hasSyncContent
                        ? 'On'
                        : 'Nothing chosen';
            return SettingsList(
              sections: [
                SettingsSection(
                  title: const Text('Your own cloud storage'),
                  bottomInfo: const Text(
                      'Keeps your history and library the same on every device, '
                      'through a WebDAV server that you choose.'),
                  tiles: [
                    SettingsCategoryTile(
                      icon: SF.sync,
                      title: 'WebDAV',
                      value: status,
                      onTap: () => _open('/settings/webdav/'),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      );
}
