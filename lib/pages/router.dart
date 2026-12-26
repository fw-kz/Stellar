import 'package:flutter/widgets.dart';
import 'package:kazumi/pages/collect/collect_module.dart';
import 'package:kazumi/pages/my/my_module.dart';
import 'package:kazumi/pages/popular/popular_module.dart';
import 'package:kazumi/services/storage/storage.dart';

class MenuRouteItem {
  const MenuRouteItem({required this.path, required this.build});

  final String path;

  /// Builds the tab, which the shell then keeps.
  final Widget Function() build;
}

class MenuRoute {
  const MenuRoute(this.menuList);

  final List<MenuRouteItem> menuList;

  String getPath(int index) => menuList[index].path;

  int indexForPath(String path) {
    final index = menuList.indexWhere(
      (item) =>
          path == '/tab${item.path}' ||
          path == '/tab${item.path}/' ||
          path.startsWith('/tab${item.path}/'),
    );
    return index < 0 ? 0 : index;
  }
}

/// The page to open on. A choice saved for a page that no longer exists, such
/// as the old schedule, falls back to Discover.
String startupPage() {
  final saved = GStorage.getSetting(SettingsKeys.defaultStartupPage);
  final known = menu.menuList.any((item) => saved == '/tab${item.path}/');
  return known ? saved : '/tab${menu.getPath(0)}/';
}

const MenuRoute menu = MenuRoute([
  MenuRouteItem(path: '/popular', build: buildDiscoverTab),
  MenuRouteItem(path: '/collect', build: buildLibraryTab),
  MenuRouteItem(path: '/my', build: buildSettingsTab),
]);
