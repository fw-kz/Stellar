import 'package:flutter/material.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/pages/plugin_editor/plugin_catalog_view.dart';
import 'package:kazumi/pages/plugin_editor/rule_dialogs.dart';
import 'package:kazumi/plugins/plugins_controller.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class PluginShopPage extends StatefulWidget {
  const PluginShopPage({super.key, required this.controller});
  final PluginsController controller;

  @override
  State<PluginShopPage> createState() => _PluginShopPageState();
}

class _PluginShopPageState extends State<PluginShopPage> {
  Future<void> _editRepository() async {
    await showRuleRepositoryDialog(context, widget.controller);
    // A changed repository remounts the catalog through its key.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) => SettingsDetailScaffold(
        large: true,
        title: const Text('Source repository'),
        actions: [
          IconButton(
            onPressed: _editRepository,
            tooltip: 'Repository link',
            icon: const SFIcon(SF.link),
          ),
        ],
        body: SafeArea(
          top: false,
          bottom: false,
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1000),
              child: PluginCatalogView(
                key: ValueKey(widget.controller.ruleRepository),
                controller: widget.controller,
              ),
            ),
          ),
        ),
      );
}
