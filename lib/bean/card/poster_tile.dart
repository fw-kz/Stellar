import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/utils/theme.dart';

/// A 2:3 poster with the show's name under it.
class PosterTile extends StatelessWidget {
  const PosterTile({
    super.key,
    required this.item,
    required this.width,
    this.showTitle = true,
    this.onTap,
    this.badge,
    this.titleInset = 0,
  });

  final BangumiItem item;
  final double width;
  final bool showTitle;
  final VoidCallback? onTap;

  /// Small text over the poster's corner.
  final String? badge;

  /// Room left free at the end of the title.
  final double titleInset;

  static const _gap = 7.0;

  /// Two lines are always reserved so posters in a row stay level.
  static double heightFor(BuildContext context, double width,
          {bool showTitle = true}) =>
      width * 1.5 +
      (showTitle
          ? _gap + (MediaQuery.textScalerOf(context).scale(13) * 1.25 * 2) + 2
          : 0);

  void _open(BuildContext context) => ZoomCard.open(
        context,
        onTap ?? () => context.pushNamed('/info/', arguments: item),
      );

  @override
  Widget build(BuildContext context) {
    final title = item.nameCn.isEmpty ? item.name : item.nameCn;
    return Semantics(
      button: true,
      label: title,
      excludeSemantics: true,
      onTap: () => _open(context),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _open(context),
        child: SizedBox(
          width: width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: width,
                height: width * 1.5,
                child: ZoomCard(
                  radius: AppDesign.posterRadius,
                  border: const Color(0x2EFFFFFF),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      NetworkImgLayer(
                        src: item.images['large'] ?? '',
                        width: width,
                        height: width * 1.5,
                        borderRadius: BorderRadius.zero,
                      ),
                      if (badge case final badge?)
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
              if (showTitle) ...[
                const SizedBox(height: _gap),
                Padding(
                  padding: EdgeInsetsDirectional.only(end: titleInset),
                  child: Text(
                    title,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurface,
                        height: 1.25),
                  ),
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

  /// A small button at the end of each title, [_menuSize] square.
  final Widget Function(int index)? menuFor;
  final ValueChanged<BangumiItem>? onOpen;

  /// The room there is across the page.
  final double width;

  static const _menuSize = 36.0;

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
        final menu = menuFor?.call(index);
        final poster = PosterTile(
          key: ValueKey(item.id),
          item: item,
          width: tile,
          badge: badges?[index],
          titleInset: menu == null ? 0 : _menuSize - 10,
          onTap: onOpen == null ? null : () => onOpen!(item),
        );
        if (menu == null) return poster;
        return Stack(
          children: [
            poster,
            PositionedDirectional(
              top: tile * 1.5,
              end: -4,
              width: _menuSize,
              height: _menuSize,
              child: menu,
            ),
          ],
        );
      },
    );
  }
}
