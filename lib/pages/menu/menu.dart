import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/app_tab_bar.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/navigation.dart';
import 'package:kazumi/pages/menu/route_visibility.dart';
import 'package:kazumi/pages/router.dart';

class ScaffoldMenu extends StatefulWidget {
  const ScaffoldMenu({super.key, required this.location});

  final String location;

  @override
  State<ScaffoldMenu> createState() => _ScaffoldMenu();
}

class _ScaffoldMenu extends State<ScaffoldMenu> with RouteAware {
  late int _selectedIndex = menu.indexForPath(widget.location);

  /// The tabs opened so far. They are kept, so that each is as you left it
  /// and there at once.
  final _tabs = <int, Widget>{};
  DateTime? _lastExitPromptAt;

  /// The shell sits at the bottom of the root stack and stays mounted while
  /// other pages cover it, so it publishes that state for its subtree.
  bool _isCovered = false;
  Route<Object?>? _route;

  /// What the subtree is told. Most of it rebuilds then, so that waits until
  /// the page on top has stopped moving.
  bool _published = false;
  Timer? _publishing;

  @override
  void initState() {
    super.initState();
    TabBarModel.instance
      ..onSelected = _selectFromBar
      ..onSearch = _openSearch
      ..index = _selectedIndex
      ..want(this, true);
  }

  /// The bar also floats over the settings pages, which cover this shell.
  void _selectFromBar(int index) {
    if (_isCovered) {
      rootNavigatorKey.currentState
          ?.popUntil((route) => route == _route);
    }
    _selectDestination(index);
  }

  void _openSearch() {
    final top = rootNavigatorKey.currentContext;
    if (top != null) context.pushNamed<void>('/search/');
  }

  @override
  void didUpdateWidget(covariant ScaffoldMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.location != widget.location) {
      _selectedIndex = menu.indexForPath(widget.location);
      TabBarModel.instance.index = _selectedIndex;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = _route = ModalRoute.of(context);
    if (route is PageRoute<void>) {
      rootRouteObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    rootRouteObserver.unsubscribe(this);
    _publishing?.cancel();
    TabBarModel.instance.want(this, false);
    super.dispose();
  }

  @override
  void didPushNext() => _setCovered(true);

  @override
  void didPopNext() => _setCovered(false);

  void _setCovered(bool value) {
    if (!mounted || _isCovered == value) {
      return;
    }
    _isCovered = value;
    TabBarModel.instance.want(this, !value);
    _publishing?.cancel();
    _publishing = Timer(
        PageMotion.settled, () => setState(() => _published = value));
  }

  void _selectDestination(int index) {
    _lastExitPromptAt = null;
    if (index == _selectedIndex) {
      return;
    }
    setState(() => _selectedIndex = index);
    TabBarModel.instance
      ..index = index
      ..expand();
  }

  void _handleSystemBack(BuildContext context) {
    if (_selectedIndex != 0) {
      _selectDestination(0);
      return;
    }

    final now = DateTime.now();
    final lastPromptAt = _lastExitPromptAt;
    if (lastPromptAt == null ||
        now.difference(lastPromptAt) > const Duration(seconds: 2)) {
      _lastExitPromptAt = now;
      KazumiDialog.showToast(message: 'Press back again to exit', context: context);
      return;
    }

    _lastExitPromptAt = null;
    SystemNavigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    _tabs[_selectedIndex] ??= menu.menuList[_selectedIndex].build();
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          _handleSystemBack(context);
        }
      },
      child: TabBarInset(
        child: Scaffold(
          body: ColoredBox(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Stack(
              fit: StackFit.expand,
              children: [
                for (final MapEntry(key: index, value: tab) in _tabs.entries)
                  _KeptTab(
                    key: ValueKey(index),
                    shown: index == _selectedIndex,
                    covered: _published,
                    child: tab,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A tab that stays as it was while another one is open.
class _KeptTab extends StatelessWidget {
  const _KeptTab({
    super.key,
    required this.shown,
    required this.covered,
    required this.child,
  });

  final bool shown;

  /// Whether a page lies over all the tabs.
  final bool covered;
  final Widget child;

  @override
  Widget build(BuildContext context) => Offstage(
        offstage: !shown,
        child: TickerMode(
          enabled: shown,
          child: ExcludeFocus(
            excluding: !shown,
            child: HeroMode(
              enabled: shown,
              child: RouteVisibility(
                isCovered: covered && shown,
                isAside: !shown,
                child: child,
              ),
            ),
          ),
        ),
      );
}
