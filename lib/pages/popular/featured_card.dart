import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/widget/collect_button.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/bean/widget/title_block.dart';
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

  /// Lets the show's page grow out of the card.
  void _open(VoidCallback push) => ZoomCard.open(context, push);

  @override
  Widget build(BuildContext context) => ZoomCard(
        radius: 26,
        border: const Color(0x38FFFFFF),
        shadow: const BoxShadow(
            color: Color(0x59000000), blurRadius: 30, offset: Offset(0, 14)),
        face: (_) =>
            _card(_FeaturedShow(item: widget.items[_index], still: true)),
        // Holds still under a finger and while the library menu is open.
        child: _card(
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
              itemBuilder: (context, index) {
                final item = widget.items[index];
                return _FeaturedShow(
                  item: item,
                  still: RouteVisibility.isCoveredOf(context),
                  onOpen: () => _open(() =>
                      this.context.pushNamed('/info/', arguments: item)),
                  onPlay: () => _open(() => widget.onPlay(item)),
                  onMenu: (open) {
                    _menuOpen = open;
                    _restart();
                  },
                );
              },
            ),
          ),
        ),
      );

  Widget _card(Widget show) => Stack(
        fit: StackFit.expand,
        children: [
          show,
          Align(
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    _Chip(
                      child: Text(
                        widget.label,
                        style: Theme.of(context)
                            .textTheme
                            .labelMedium
                            ?.copyWith(color: Colors.white),
                      ),
                    ),
                    ExcludeSemantics(child: _Chip(child: _dots())),
                  ],
                ),
              ),
            ),
          ),
        ],
      );

  Widget _dots() => Row(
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
                color: i == _index ? Colors.white : const Color(0x80FFFFFF),
              ),
            ),
        ],
      );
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
    required this.still,
    this.onOpen,
    this.onPlay,
    this.onMenu,
  });

  final BangumiItem item;

  /// Whether the card is out of sight or on the move, when the system's own
  /// library button can't be on it.
  final bool still;
  final VoidCallback? onOpen;
  final VoidCallback? onPlay;

  /// The library menu opened or closed.
  final ValueChanged<bool>? onMenu;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onOpen,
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
              padding: const EdgeInsets.only(top: 60),
              child: TitleBlock(
                title: TitleLogo(item: item),
                line: item.metaTags.take(3).join('  •  '),
                buttons: Row(
                  children: [
                    Expanded(child: PlayPill(onPressed: onPlay ?? () {})),
                    const SizedBox(
                        width: TitleBlock.sideButton - TitleBlock.buttonHeight),
                    CollectButton.glass(
                      bangumiItem: item,
                      size: TitleBlock.buttonHeight,
                      still: still,
                      onOpen: () => onMenu?.call(true),
                      onClose: () => onMenu?.call(false),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
