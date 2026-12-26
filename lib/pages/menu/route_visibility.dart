import 'package:flutter/material.dart';

/// Whether the surrounding subtree can be seen.
///
/// Published by the page that owns the route, so long-lived children can stop
/// background work while hidden instead of inspecting the navigation stack.
class RouteVisibility extends InheritedWidget {
  const RouteVisibility({
    super.key,
    required this.isCovered,
    this.isAside = false,
    required super.child,
  });

  /// Another page lies over it.
  final bool isCovered;

  /// It is in a tab that isn't the open one.
  final bool isAside;

  static RouteVisibility? _of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<RouteVisibility>();

  /// Subscribes; dependents are notified only when the state flips.
  static bool isCoveredOf(BuildContext context) =>
      _of(context)?.isCovered ?? false;

  /// Whether it is out of sight for either reason. Subscribes too.
  static bool isHiddenOf(BuildContext context) {
    final state = _of(context);
    return state != null && (state.isCovered || state.isAside);
  }

  @override
  bool updateShouldNotify(RouteVisibility oldWidget) =>
      isCovered != oldWidget.isCovered || isAside != oldWidget.isAside;
}
