import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/navigation.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/theme.dart';

class AppTab {
  const AppTab({required this.label, required this.icon, required this.symbol});

  final String label;
  final IconData icon;

  /// SF Symbol name, for the system tab bar.
  final String symbol;
}

const appTabs = [
  AppTab(
      label: 'Discover', icon: SF.tabDiscover, symbol: 'sparkles.tv.fill'),
  AppTab(
      label: 'Library', icon: SF.tabLibrary, symbol: 'rectangle.stack.fill'),
  AppTab(label: 'Settings', icon: SF.tabSettings, symbol: 'gearshape.fill'),
];

/// What the tab bar shows, shared by the pages that want it and whichever
/// bar is on screen.
///
/// On iOS 26 and later the bar is a real `UITabBarController` that floats
/// over the whole app (see `StarumiNative.swift`), so Apple draws the glass
/// and splits the bar in two when you scroll. Elsewhere [AppTabBar] is drawn
/// here to match.
class TabBarModel extends ChangeNotifier {
  TabBarModel._() {
    channel.setMethodCallHandler((call) async {
      switch (call.method) {
        case 'select':
          onSelected?.call(call.arguments as int);
        case 'search':
          onSearch?.call();
      }
    });
  }

  static final TabBarModel instance = TabBarModel._();
  static const channel = MethodChannel('starumi/tabbar');

  /// Height the bar takes above the home indicator's area.
  static const inset = 58.0;

  ValueChanged<int>? onSelected;
  VoidCallback? onSearch;

  final Set<Object> _pages = {};
  int _popups = 0;
  int _index = 0;
  bool _dark = true;
  bool _queued = false;

  int get index => _index;
  bool get visible => _pages.isNotEmpty && _popups == 0;
  bool get showLabels => GStorage.getSetting(SettingsKeys.showTabLabels);

  set index(int value) {
    if (_index == value) return;
    _index = value;
    refresh();
  }

  /// Whether the bar sits on dark pages.
  bool get dark => _dark;
  set dark(bool value) {
    if (_dark == value) return;
    _dark = value;
    refresh();
  }

  /// [page] is on top and wants the bar, or no longer does.
  void want(Object page, bool wanted) {
    if (wanted ? _pages.add(page) : _pages.remove(page)) refresh();
  }

  void _popupChanged(int by) {
    _popups += by;
    refresh();
  }

  /// Sends the current state on, once per frame however much changed.
  void refresh() {
    if (_queued) return;
    _queued = true;
    scheduleMicrotask(() {
      _queued = false;
      notifyListeners();
      if (GlassSupport.native) unawaited(_send());
    });
  }

  Future<void> _send() async {
    final accent = chosenAccent();
    try {
      await channel.invokeMethod<void>('update', {
        'visible': visible,
        'index': _index,
        'labels': showLabels,
        'accent': accent?.toARGB32(),
        'dark': _dark,
        'tabs': [
          for (final tab in appTabs) {'title': tab.label, 'symbol': tab.symbol},
        ],
      });
    } on MissingPluginException {
      // Tests.
    }
  }

  /// Grows a split bar back to full size.
  void expand() {
    if (GlassSupport.native) {
      unawaited(channel.invokeMethod<void>('expand').catchError((_) {}));
    }
  }
}

/// Steps the bar aside for sheets and dialogs, which it would cover.
class TabBarPopupObserver extends NavigatorObserver {
  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) TabBarModel.instance._popupChanged(1);
  }

  @override
  void didPop(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) TabBarModel.instance._popupChanged(-1);
  }

  @override
  void didRemove(Route<dynamic> route, Route<dynamic>? previousRoute) {
    if (route is PopupRoute) TabBarModel.instance._popupChanged(-1);
  }
}

/// Keeps the bar in step with the theme, and draws it over [child] where the
/// system one isn't available.
class TabBarHost extends StatelessWidget {
  const TabBarHost({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final model = TabBarModel.instance
      ..dark = Theme.of(context).brightness == Brightness.dark;
    if (GlassSupport.native) return child;
    return Stack(
      children: [
        child,
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: ListenableBuilder(
            listenable: model,
            builder: (context, _) => IgnorePointer(
              ignoring: !model.visible,
              child: AnimatedSlide(
                offset: Offset(0, model.visible ? 0 : 1.3),
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                child: AppTabBar(
                  index: model.index,
                  showLabels: model.showLabels,
                  onSelected: (index) => model.onSelected?.call(index),
                  onSearch: () => model.onSearch?.call(),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Keeps a page's content clear of the bar and softens what scrolls under it.
class TabBarInset extends StatelessWidget {
  const TabBarInset({super.key, required this.child, this.blur = true});

  final Widget child;
  final bool blur;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    // The keyboard covers the bar.
    final typing = media.viewInsets.bottom > 0;
    final bottom =
        typing ? 0.0 : media.viewPadding.bottom + TabBarModel.inset;
    final content = MediaQuery(
      data: media.copyWith(
        padding: media.padding.copyWith(bottom: bottom),
        viewPadding: media.viewPadding.copyWith(bottom: bottom),
      ),
      child: child,
    );
    // Always wrapped, so the page keeps its state when the keyboard opens.
    return EdgeBlur(
      bottom: blur && !typing ? bottom + 34 : 0,
      child: content,
    );
  }
}

/// A page above the tabs that keeps the bar on screen while it is on top.
class TabBarPage extends StatefulWidget {
  const TabBarPage({super.key, required this.child});

  final Widget child;

  @override
  State<TabBarPage> createState() => _TabBarPageState();
}

class _TabBarPageState extends State<TabBarPage> with RouteAware {
  @override
  void initState() {
    super.initState();
    TabBarModel.instance.want(this, true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<void>) rootRouteObserver.subscribe(this, route);
  }

  @override
  void dispose() {
    rootRouteObserver.unsubscribe(this);
    TabBarModel.instance.want(this, false);
    super.dispose();
  }

  @override
  void didPushNext() => TabBarModel.instance.want(this, false);

  @override
  void didPopNext() => TabBarModel.instance.want(this, true);

  @override
  Widget build(BuildContext context) => TabBarInset(child: widget.child);
}

/// The floating tab bar for iOS 25 and earlier, with search as its own button.
class AppTabBar extends StatelessWidget {
  const AppTabBar({
    super.key,
    required this.index,
    required this.onSelected,
    required this.onSearch,
    this.showLabels = true,
  });

  final int index;
  final bool showLabels;
  final ValueChanged<int> onSelected;
  final VoidCallback onSearch;

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    return Padding(
      padding: EdgeInsets.fromLTRB(21, 8, 21, math.max(12, bottom - 13)),
      child: Align(
        alignment: Alignment.bottomCenter,
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: MediaQuery.withClampedTextScaling(
            maxScaleFactor: 1.2,
            child: Row(
              children: [
                Expanded(
                  child: _LensBar(
                    index: index,
                    showLabels: showLabels,
                    onSelected: onSelected,
                  ),
                ),
                const SizedBox(width: 8),
                GlassIconButton(
                  icon: SF.search,
                  symbol: 'magnifyingglass',
                  label: 'Search',
                  size: _LensBar.height,
                  onPressed: onSearch,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A glass capsule whose selection lifts into a lens while touched: it can be
/// slid along the bar and bends the icons beneath it.
class _LensBar extends StatefulWidget {
  const _LensBar({
    required this.index,
    required this.showLabels,
    required this.onSelected,
  });

  static const height = 62.0;

  final int index;
  final bool showLabels;
  final ValueChanged<int> onSelected;

  @override
  State<_LensBar> createState() => _LensBarState();
}

class _LensBarState extends State<_LensBar> with TickerProviderStateMixin {
  static const _inset = 4.0;
  static final _spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: 420,
    ratio: 0.78,
  );

  late final _position = AnimationController.unbounded(
    vsync: this,
    value: widget.index.toDouble(),
  );
  late final _lift = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  double _width = 1;

  @override
  void didUpdateWidget(_LensBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.index != widget.index) _settle(widget.index);
  }

  @override
  void dispose() {
    _position.dispose();
    _lift.dispose();
    super.dispose();
  }

  double get _tabWidth => (_width - _inset * 2) / appTabs.length;

  int _tabAt(double x) =>
      ((x - _inset) / _tabWidth).floor().clamp(0, appTabs.length - 1);

  void _settle(int index) {
    if (MediaQuery.disableAnimationsOf(context)) {
      _position.value = index.toDouble();
    } else {
      _position.animateWith(
        SpringSimulation(
          _spring,
          _position.value,
          index.toDouble(),
          _position.velocity,
        ),
      );
    }
  }

  void _select(int index) {
    _lift.reverse();
    _settle(index);
    if (index != widget.index) HapticFeedback.selectionClick();
    // Also when unchanged: that returns to the tab's first page.
    widget.onSelected(index);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, box) {
        _width = box.maxWidth;
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTapDown: (details) {
            _lift.forward();
            _settle(_tabAt(details.localPosition.dx));
          },
          onTapUp: (details) => _select(_tabAt(details.localPosition.dx)),
          onTapCancel: () {
            _lift.reverse();
            _settle(widget.index);
          },
          onHorizontalDragStart: (_) => _lift.forward(),
          onHorizontalDragUpdate: (details) {
            final x = (details.localPosition.dx - _inset) / _tabWidth - 0.5;
            _position.value = x.clamp(-0.1, appTabs.length - 0.9);
          },
          onHorizontalDragEnd: (_) =>
              _select(_position.value.round().clamp(0, appTabs.length - 1)),
          onHorizontalDragCancel: () => _select(widget.index),
          child: SizedBox(
            height: _LensBar.height,
            child: AnimatedBuilder(
              animation: Listenable.merge([_position, _lift]),
              builder: (context, _) {
                final lift = Curves.easeOut.transform(_lift.value);
                final speed = (_position.velocity.abs() / 14).clamp(0.0, 1.0);
                final left = _inset + _position.value * _tabWidth;
                final near = _position.value.round();
                return Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Positioned.fill(
                      child: Glass(
                        child: Stack(
                          children: [
                            Positioned(
                              left: left,
                              top: _inset,
                              bottom: _inset,
                              width: _tabWidth,
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: scheme.onSurface.withValues(
                                    alpha: 0.13 * (1 - lift),
                                  ),
                                  borderRadius: BorderRadius.circular(100),
                                ),
                              ),
                            ),
                            Positioned.fill(
                              left: _inset,
                              right: _inset,
                              child: Row(
                                children: [
                                  for (var i = 0; i < appTabs.length; i++)
                                    Expanded(
                                      child: _TabLabel(
                                        tab: appTabs[i],
                                        showLabel: widget.showLabels,
                                        selected: i == near,
                                        active: i == widget.index,
                                        onTap: () => _select(i),
                                      ),
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    if (lift > 0.02)
                      Positioned(
                        left: left - 8 * lift - 8 * speed,
                        top: _inset - 8 * lift + 4 * speed,
                        bottom: _inset - 8 * lift + 4 * speed,
                        width: _tabWidth + 16 * lift + 16 * speed,
                        child: const IgnorePointer(
                          child: Glass(
                            style: GlassStyle.lens,
                            child: SizedBox.expand(),
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        );
      },
    );
  }
}

class _TabLabel extends StatelessWidget {
  const _TabLabel({
    required this.tab,
    required this.showLabel,
    required this.selected,
    required this.active,
    required this.onTap,
  });

  final AppTab tab;
  final bool showLabel;

  /// Under the lens right now.
  final bool selected;

  /// The page being shown.
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected
        ? scheme.primary
        : scheme.onSurface.withValues(alpha: 0.82);
    return Semantics(
      button: true,
      selected: active,
      label: tab.label,
      excludeSemantics: true,
      onTap: onTap,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          SFIcon(tab.icon, size: showLabel ? 24 : 27, color: color),
          if (showLabel) const SizedBox(height: 3),
          if (showLabel) Text(
            tab.label,
            maxLines: 1,
            style: TextStyle(
              fontFamily: AppleFont.text,
              color: color,
              fontSize: 10,
              letterSpacing: 0.1,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}
