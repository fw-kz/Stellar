import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/glass_menu_button.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/pages/collect/collect_controller.dart';
import 'package:kazumi/bean/widget/symbols.dart';

/// How a category looks on buttons and in menus.
extension CollectTypeSymbol on CollectType {
  IconData get icon => switch (this) {
        CollectType.none => SF.plus,
        CollectType.watching => SF.playCircle,
        CollectType.planToWatch => SF.bookmarkFill,
        CollectType.onHold => SF.pauseCircle,
        CollectType.watched => SF.check,
        CollectType.abandoned => SF.block,
      };

  /// SF Symbol name.
  String get symbol => SF.names[icon]!;
}

class CollectButton extends StatefulWidget {
  const CollectButton({
    super.key,
    required this.bangumiItem,
    this.color = Colors.white,
    this.onOpen,
    this.onClose,
  })  : _isExtended = false,
        still = false,
        glassSize = null;

  const CollectButton.extend({
    super.key,
    required this.bangumiItem,
    this.color = Colors.white,
    this.onOpen,
    this.onClose,
  })  : _isExtended = true,
        still = false,
        glassSize = null;

  /// A round glass button.
  const CollectButton.glass({
    super.key,
    required this.bangumiItem,
    double size = 44,
    this.still = false,
    this.onOpen,
    this.onClose,
  })  : _isExtended = false,
        color = Colors.white,
        glassSize = size;

  final BangumiItem bangumiItem;
  final Color color;
  final bool _isExtended;
  final double? glassSize;

  /// Only a picture of the button, to go along with a moving card.
  final bool still;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  State<CollectButton> createState() => _CollectButtonState();
}

class _CollectButtonState extends State<CollectButton> {
  final _collectController = inject<CollectController>();

  Future<void> _selectType(CollectType type) async {
    if (!mounted ||
        type.value == _collectController.getCollectType(widget.bangumiItem)) {
      return;
    }
    await _collectController.addCollect(widget.bangumiItem, type: type.value);
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final collectType = CollectType.fromValue(
      _collectController.getCollectType(widget.bangumiItem),
    );
    if (widget.glassSize case final size?) {
      if (widget.still) {
        return GlassStill(icon: collectType.icon, size: size);
      }
      return GlassMenuButton(
        icon: collectType.icon,
        symbol: collectType.symbol,
        label: 'Library: ${collectType.label}',
        size: size,
        onOpen: widget.onOpen,
        onClose: widget.onClose,
        entries: [
          for (final type in CollectType.values)
            GlassMenuEntry(
              label: type.label,
              symbol: type == CollectType.none ? 'minus.circle' : type.symbol,
              selected: type == collectType,
              onPressed: () => _selectType(type),
            ),
        ],
      );
    }
    return KazumiMenuButton(
      onClose: widget.onClose,
      onOpen: widget.onOpen,
      crossAxisUnconstrained: false,
      builder: (context, toggle) => widget._isExtended
          ? FilledButton.icon(
              onPressed: toggle,
              icon: SFIcon(collectType.icon),
              label: Text(collectType.label),
            )
          : IconButton(
              onPressed: toggle,
              tooltip: collectType.label,
              icon: SFIcon(collectType.icon, color: widget.color),
            ),
      menuChildren: [
        for (final type in CollectType.values)
          KazumiMenuItem(
            label: type.label,
            selected: type == collectType,
            onPressed: () => _selectType(type),
          ),
      ],
    );
  }
}
