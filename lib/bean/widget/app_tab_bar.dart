import 'dart:math' as math;

import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/cupertino.dart' show CupertinoIcons;
import 'package:flutter/material.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/utils/theme.dart';

class AppTab {
  const AppTab({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.symbol,
    required this.selectedSymbol,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;

  /// SF Symbol names, for the system tab bar.
  final String symbol;
  final String selectedSymbol;
}

const appTabs = [
  AppTab(
    label: 'Discover',
    icon: CupertinoIcons.sparkles,
    selectedIcon: CupertinoIcons.sparkles,
    symbol: 'sparkles.tv',
    selectedSymbol: 'sparkles.tv.fill',
  ),
  AppTab(
    label: 'Library',
    icon: CupertinoIcons.rectangle_stack,
    selectedIcon: CupertinoIcons.rectangle_stack_fill,
    symbol: 'rectangle.stack',
    selectedSymbol: 'rectangle.stack.fill',
  ),
  AppTab(
    label: 'Settings',
    icon: CupertinoIcons.gear_alt,
    selectedIcon: CupertinoIcons.gear_alt_fill,
    symbol: 'gearshape',
    selectedSymbol: 'gearshape.fill',
  ),
];

/// The floating tab bar, with search as its own button.
///
/// On iOS 26 and later this is the system tab bar, so Apple draws the glass,
/// the lens under your finger and the search button. Elsewhere it is drawn
/// here to match.
class AppTabBar extends StatefulWidget {
  const AppTabBar({
    super.key,
    required this.index,
    required this.onSelected,
    required this.onSearch,
  });

  final int index;
  final ValueChanged<int> onSelected;

  /// Opens search; completes when search is closed again.
  final Future<void> Function() onSearch;

  @override
  State<AppTabBar> createState() => _AppTabBarState();
}

class _AppTabBarState extends State<AppTabBar> {
  final _search = CNTabBarSearchController();
  bool _searching = false;

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _openSearch() async {
    if (_searching) return;
    _searching = true;
    try {
      await widget.onSearch();
    } finally {
      _searching = false;
      // Hands the selection back to the tab underneath.
      if (mounted) _search.deactivateSearch();
    }
  }

  @override
  Widget build(BuildContext context) {
    final bottom = MediaQuery.viewPaddingOf(context).bottom;
    if (GlassSupport.native) {
      return Padding(
        // The system bar sits a little into the home indicator's area.
        padding: EdgeInsets.only(bottom: math.max(0, bottom - 13)),
        child: CNTabBar(
          items: [
            for (final tab in appTabs)
              CNTabBarItem(
                label: tab.label,
                icon: CNSymbol(tab.symbol),
                activeIcon: CNSymbol(tab.selectedSymbol),
              ),
          ],
          currentIndex: widget.index,
          onTap: widget.onSelected,
          tint: Theme.of(context).colorScheme.primary,
          searchController: _search,
          searchItem: CNTabBarSearchItem(
            onSearchActiveChanged: (active) {
              if (active) _openSearch();
            },
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(21, 8, 21, math.max(21, bottom - 13)),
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
                    index: widget.index,
                    onSelected: widget.onSelected,
                  ),
                ),
                const SizedBox(width: 8),
                GlassIconButton(
                  icon: CupertinoIcons.search,
                  symbol: 'magnifyingglass',
                  label: 'Search',
                  size: _LensBar.height,
                  onPressed: _openSearch,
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
  const _LensBar({required this.index, required this.onSelected});

  static const height = 62.0;

  final int index;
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
    if (index != widget.index) {
      HapticFeedback.selectionClick();
      widget.onSelected(index);
    }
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
    required this.selected,
    required this.active,
    required this.onTap,
  });

  final AppTab tab;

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
          Icon(selected ? tab.selectedIcon : tab.icon, size: 24, color: color),
          const SizedBox(height: 2),
          Text(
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
