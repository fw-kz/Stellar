import 'package:flutter/material.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/settings/settings_dropdown_tile.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/modules/collect/collect_layout.dart';
import 'package:kazumi/pages/router.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class InterfaceSettingsPage extends StatefulWidget {
  const InterfaceSettingsPage({super.key});

  @override
  State<InterfaceSettingsPage> createState() => _InterfaceSettingsPageState();
}

class _InterfaceSettingsPageState extends State<InterfaceSettingsPage> {
  late bool showRating;
  late String defaultPage;
  late CollectLayout _defaultCollectLayout;
  bool _savingCollectLayout = false;
  static const Map<String, String> defaultPageMap = {
    '/tab/popular/': 'Discover',
    '/tab/collect/': 'Library',
    '/tab/my/': 'Settings',
  };

  @override
  void initState() {
    super.initState();
    showRating = GStorage.getSetting(SettingsKeys.showRating);
    defaultPage = startupPage();
    _defaultCollectLayout = CollectLayout.fromValue(
      GStorage.getSetting(SettingsKeys.defaultCollectLayout),
    );
  }

  void updateDefaultPage(String page) {
    GStorage.putSetting(SettingsKeys.defaultStartupPage, page);
    setState(() {
      defaultPage = page;
    });
  }

  Future<void> _updateDefaultCollectLayout(CollectLayout layout) async {
    if (_savingCollectLayout || layout == _defaultCollectLayout) return;
    setState(() => _savingCollectLayout = true);
    try {
      await GStorage.putSetting(SettingsKeys.defaultCollectLayout, layout.name);
      if (mounted) setState(() => _defaultCollectLayout = layout);
    } catch (_) {
      if (mounted) KazumiDialog.showToast(message: 'Couldn\'t save the default layout. Try again');
    } finally {
      if (mounted) setState(() => _savingCollectLayout = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SettingsDetailScaffold(
      title: Text('Interface'),
      body: SettingsList(
        sections: [
          SettingsSection(title: Text('Startup'), tiles: [
            SettingsDropdownTile<String>(
              leading: SF.home,
              title: const Text('Start screen'),
              description: const Text('The page the app opens on'),
              value: defaultPage,
              options: defaultPageMap,
              fallbackLabel: 'Discover',
              onChanged: updateDefaultPage,
            ),
          ]),
          SettingsSection(title: Text('What to show'), tiles: [
            SettingsDropdownTile<CollectLayout>(
              leading: SF.grid,
              title: const Text('Library default layout'),
              description: const Text('Used next time you open the Library'),
              enabled: !_savingCollectLayout,
              value: _defaultCollectLayout,
              options: {
                for (final layout in CollectLayout.values) layout: layout.label,
              },
              onChanged: _updateDefaultCollectLayout,
            ),
            SettingsTile.switchTile(
              leading: SF.starFill,
              onToggle: (value) async {
                showRating = value ?? !showRating;
                await GStorage.putSetting(SettingsKeys.showRating, showRating);
                setState(() {});
              },
              title: Text('Show ratings'),
              description: Text('Hides ratings in lists and details when off'),
              initialValue: showRating,
            ),
          ]),
        ],
      ),
    );
  }
}
