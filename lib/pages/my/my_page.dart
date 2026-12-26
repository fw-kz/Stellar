import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';

import 'package:kazumi/pages/menu/route_visibility.dart';
import 'package:kazumi/pages/my/my_controller.dart';
import 'package:kazumi/pages/my/my_space_view.dart';
import 'package:kazumi/pages/settings/settings_summary.dart';

class MyPage extends StatefulWidget {
  const MyPage({super.key, required this.controller});

  final MyController controller;

  @override
  State<MyPage> createState() => _MyPageState();
}

class _MyPageState extends State<MyPage> {
  bool _attached = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _setAttached(!RouteVisibility.isCoveredOf(context));
  }

  @override
  void didUpdateWidget(covariant MyPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_attached && oldWidget.controller != widget.controller) {
      oldWidget.controller.detach();
      widget.controller.attach();
    }
  }

  @override
  void dispose() {
    _setAttached(false);
    super.dispose();
  }

  void _setAttached(bool value) {
    if (_attached == value) return;
    _attached = value;
    if (value) {
      widget.controller.attach();
    } else {
      widget.controller.detach();
    }
  }

  void _open(MyDestination destination) =>
      context.pushNamed(switch (destination) {
        MyDestination.theme => '/settings/theme',
        MyDestination.player => '/settings/player',
        MyDestination.rules => '/settings/plugin/',
        MyDestination.history => '/settings/history/',
        MyDestination.downloads => '/settings/download/',
        MyDestination.sync => '/settings/sync',
        MyDestination.storage => '/settings/storage',
        MyDestination.about => '/settings/about/',
        MyDestination.all => '/settings/',
      });

  @override
  Widget build(BuildContext context) {
    // Rebuilt on the way back from a page that changed one of the values.
    RouteVisibility.isCoveredOf(context);
    return Observer(
      builder: (context) {
        final stats = widget.controller.watchStats;
        return MySpaceView(
          stats: stats,
          onOpen: _open,
          values: {
            if (stats.downloadTaskCount > 0)
              MyDestination.downloads: '${stats.downloadTaskCount}',
            MyDestination.rules: SettingsSummary.sources(),
            MyDestination.theme: SettingsSummary.theme(),
            MyDestination.sync: SettingsSummary.sync(),
            MyDestination.about: SettingsSummary.version(),
          },
        );
      },
    );
  }
}
