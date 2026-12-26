import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/widget/collect_button.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/title_logo.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/pages/menu/route_visibility.dart';
import 'package:kazumi/utils/show_palette.dart';

/// The big card at the top of Discover, one show at a time.
class FeaturedCard extends StatefulWidget {
  const FeaturedCard({
    super.key,
    required this.items,
    required this.label,
    required this.onColour,
    required this.onPlay,
  });

  final List<BangumiItem> items;
  final String label;

  /// Told the shade the page behind should take.
  final ValueChanged<Color> onColour;
  final ValueChanged<BangumiItem> onPlay;

  @override
  State<FeaturedCard> createState() => _FeaturedCardState();
}

class _FeaturedCardState extends State<FeaturedCard> {
  final _pages = PageController();
  Timer? _timer;
  int _index = 0;
  bool _menuOpen = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _tellColour();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _restart();
  }

  void _tellColour() {
    final palette =
        ShowPalette.parse(widget.items[_index].images['color']) ??
            ShowPalette.neutral;
    widget.onColour(palette.glow);
  }

  void _pause() => _timer?.cancel();

  void _restart() {
    _pause();
    if (!mounted) return;
    if (_menuOpen ||
        MediaQuery.disableAnimationsOf(context) ||
        RouteVisibility.isCoveredOf(context)) {
      return;
    }
    _timer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!_pages.hasClients) return;
      _pages.animateToPage(
        (_index + 1) % widget.items.length,
        duration: const Duration(milliseconds: 500),
        curve: Curves.easeInOutCubic,
      );
    });
  }

  @override
  void dispose() {
    _pause();
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final corners = BorderRadius.circular(26);
    return Container(
      foregroundDecoration: BoxDecoration(
        borderRadius: corners,
        border: Border.all(color: const Color(0x38FFFFFF), width: 0.7),
      ),
      decoration: BoxDecoration(
        borderRadius: corners,
        boxShadow: const [
          BoxShadow(
              color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 14)),
        ],
      ),
      child: ClipRRect(
        borderRadius: corners,
        child: Stack(
          children: [
            // Holds still under a finger and while the library menu is open.
            Listener(
              onPointerDown: (_) => _pause(),
              onPointerUp: (_) => _restart(),
              onPointerCancel: (_) => _restart(),
              child: PageView.builder(
                controller: _pages,
                itemCount: widget.items.length,
                onPageChanged: (index) {
                  setState(() => _index = index);
                  _tellColour();
                  _restart();
                },
                itemBuilder: (_, index) => _FeaturedShow(
                  item: widget.items[index],
                  onPlay: () => widget.onPlay(widget.items[index]),
                  onMenu: (open) {
                    _menuOpen = open;
                    _restart();
                  },
                ),
              ),
            ),
            Positioned(
              top: 14,
              left: 14,
              child: IgnorePointer(
                child: _Chip(
                  child: Text(
                    widget.label,
                    style: Theme.of(context)
                        .textTheme
                        .labelMedium
                        ?.copyWith(color: Colors.white),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 14,
              right: 14,
              child: IgnorePointer(
                child: ExcludeSemantics(
                  child: _Chip(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (var i = 0; i < widget.items.length; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 250),
                            margin: EdgeInsets.only(left: i == 0 ? 0 : 6),
                            width: i == _index ? 16 : 6,
                            height: 6,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(3),
                              color: i == _index
                                  ? Colors.white
                                  : const Color(0x80FFFFFF),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
        height: 30,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        alignment: Alignment.center,
        decoration: const ShapeDecoration(
          color: Color(0x8C1C1C1E),
          shape: StadiumBorder(),
        ),
        child: child,
      );
}

class _FeaturedShow extends StatelessWidget {
  const _FeaturedShow({
    required this.item,
    required this.onPlay,
    required this.onMenu,
  });

  final BangumiItem item;
  final VoidCallback onPlay;

  /// The library menu opened or closed.
  final ValueChanged<bool> onMenu;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () => context.pushNamed('/info/', arguments: item),
      child: LayoutBuilder(
        builder: (context, box) => Stack(
          fit: StackFit.expand,
          children: [
            NetworkImgLayer(
              src: item.images['large'],
              width: box.maxWidth,
              height: box.maxHeight,
              borderRadius: BorderRadius.zero,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Color(0x33000000),
                    Color(0x00000000),
                    Color(0x00000000),
                    Color(0x99000000),
                    Color(0xE6000000),
                  ],
                  stops: [0, 0.2, 0.42, 0.72, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(18, 60, 18, 18),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Flexible(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.bottomCenter,
                      child: ConstrainedBox(
                        constraints:
                            BoxConstraints(maxWidth: box.maxWidth - 36),
                        child: TitleLogo(item: item),
                      ),
                    ),
                  ),
                  if (item.metaTags.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      item.metaTags.take(3).join('  •  '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context)
                          .textTheme
                          .bodyMedium
                          ?.copyWith(color: const Color(0xE6FFFFFF)),
                    ),
                  ],
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      Expanded(child: PlayPill(onPressed: onPlay)),
                      const SizedBox(width: 12),
                      CollectButton.glass(
                        bangumiItem: item,
                        size: 50,
                        onOpen: () => onMenu(true),
                        onClose: () => onMenu(false),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
