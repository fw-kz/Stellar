import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/utils/theme.dart';

/// A 2:3 poster with the show's name under it.
class PosterTile extends StatefulWidget {
  const PosterTile({
    super.key,
    required this.item,
    required this.width,
    this.showTitle = true,
    this.onTap,
    this.badge,
  });

  final BangumiItem item;
  final double width;
  final bool showTitle;
  final VoidCallback? onTap;

  /// Small text over the poster's corner.
  final String? badge;

  static const _gap = 7.0;

  /// Two lines are always reserved so posters in a row stay level.
  static double heightFor(BuildContext context, double width,
          {bool showTitle = true}) =>
      width * 1.5 +
      (showTitle
          ? _gap + (MediaQuery.textScalerOf(context).scale(13) * 1.25 * 2) + 2
          : 0);

  /// The same show can be in several rows, but only the poster that was
  /// tapped may fly to its page.
  static final _flying = ValueNotifier<Object?>(null);

  @override
  State<PosterTile> createState() => _PosterTileState();
}

class _PosterTileState extends State<PosterTile> {
  void _open() {
    PosterTile._flying.value = this;
    final onTap = widget.onTap;
    if (onTap != null) return onTap();
    context.pushNamed('/info/', arguments: widget.item);
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final width = widget.width;
    final title = item.nameCn.isEmpty ? item.name : item.nameCn;
    final corners = BorderRadius.circular(AppDesign.posterRadius);
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      onTap: _open,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _open,
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: width,
                height: width * 1.5,
                foregroundDecoration: BoxDecoration(
                  borderRadius: corners,
                  border:
                      Border.all(color: const Color(0x2EFFFFFF), width: 0.5),
                ),
                child: ClipRRect(
                  borderRadius: corners,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      ValueListenableBuilder(
                        valueListenable: PosterTile._flying,
                        builder: (_, flying, child) =>
                            HeroMode(enabled: flying == this, child: child!),
                        child: Hero(
                          tag: item.id,
                          flightShuttleBuilder:
                              NetworkImgLayer.heroFlightShuttleBuilder,
                          child: NetworkImgLayer(
                            src: item.images['large'] ?? '',
                            width: width,
                            height: width * 1.5,
                          ),
                        ),
                      ),
                      if (widget.badge case final badge?)
                        Align(
                          alignment: Alignment.bottomLeft,
                          child: Container(
                            margin: const EdgeInsets.all(6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 7, vertical: 3),
                            decoration: BoxDecoration(
                              color: const Color(0xB3000000),
                              borderRadius: BorderRadius.circular(7),
                            ),
                            child: Text(
                              badge,
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(color: Colors.white),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (widget.showTitle) ...[
                const SizedBox(height: PosterTile._gap),
                Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                      color: Theme.of(context).colorScheme.onSurface,
                      height: 1.25),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Posters in columns, as many as fit.
class SliverPosterGrid extends StatelessWidget {
  const SliverPosterGrid({
    super.key,
    required this.items,
    required this.width,
    this.badges,
    this.menuFor,
    this.onOpen,
  });

  final List<BangumiItem> items;

  /// Small text for each poster's corner.
  final List<String?>? badges;

  /// A button for the top corner of each poster.
  final Widget Function(int index)? menuFor;
  final ValueChanged<BangumiItem>? onOpen;

  /// The room there is across the page.
  final double width;

  @override
  Widget build(BuildContext context) {
    const gap = AppDesign.posterSpacing;
    final columns = ((width + gap) / (130 + gap)).ceil().clamp(3, 12);
    final tile = (width - gap * (columns - 1)) / columns;
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: columns,
        crossAxisSpacing: gap,
        mainAxisSpacing: 14,
        mainAxisExtent: PosterTile.heightFor(context, tile),
      ),
      itemCount: items.length,
      itemBuilder: (_, index) {
        final item = items[index];
        final poster = PosterTile(
          key: ValueKey(item.id),
          item: item,
          width: tile,
          badge: badges?[index],
          onTap: onOpen == null ? null : () => onOpen!(item),
        );
        final menu = menuFor?.call(index);
        if (menu == null) return poster;
        return Stack(
          children: [
            poster,
            Positioned(top: 0, right: 0, child: menu),
          ],
        );
      },
    );
  }
}
