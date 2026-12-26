import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/services/network/proxy_manager.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class ProxySettingsPage extends StatefulWidget {
  const ProxySettingsPage({super.key});

  @override
  State<ProxySettingsPage> createState() => _ProxySettingsPageState();
}

class _ProxySettingsPageState extends State<ProxySettingsPage> {
  Future<void> _setProxyEnabled(bool value) async {
    if (value && !GStorage.getSetting(SettingsKeys.proxyConfigured)) {
      KazumiDialog.showToast(message: 'Test your proxy in Proxy setup first');
      return;
    }
    await GStorage.putSetting(SettingsKeys.proxyEnable, value);
    if (value) {
      ProxyManager.applyProxy();
    } else {
      ProxyManager.clearProxy();
    }
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final proxyEnabled = GStorage.getSetting(SettingsKeys.proxyEnable);
    return SettingsDetailScaffold(
      title: const Text('Network'),
      body: SettingsList(
        sections: [
          SettingsSection(
            title: const Text('Proxy'),
            tiles: [
              SettingsTile.switchTile(
                leading: SF.key,
                onToggle: (value) => _setProxyEnabled(value ?? !proxyEnabled),
                title: const Text('Use a proxy'),
                description: const Text('Send network traffic through a proxy server'),
                initialValue: proxyEnabled,
              ),
              SettingsTile(
                leading: SF.sliders,
                onPressed: (_) async {
                  await context.pushNamed('/settings/proxy/editor');
                  if (mounted) setState(() {});
                },
                title: const Text('Proxy setup'),
                description: const Text('Set the proxy address and sign-in'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
