import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/glass_menu_button.dart';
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

typedef CollectButtonBuilder = Widget Function(
    BuildContext context, CollectType type, VoidCallback? toggle);

/// Opens a menu that puts a show into one of the Library's categories.
class CollectButton extends StatefulWidget {
  /// A round glass button.
  const CollectButton.glass({
    super.key,
    required this.bangumiItem,
    this.size = 44,
    this.still = false,
    this.onOpen,
    this.onClose,
  }) : builder = null;

  /// A button of any other kind, which gets the show's category to display.
  const CollectButton.custom({
    super.key,
    required this.bangumiItem,
    required CollectButtonBuilder this.builder,
    this.onOpen,
    this.onClose,
  })  : still = false,
        size = 0;

  final BangumiItem bangumiItem;

  /// Of the glass button.
  final double size;
  final CollectButtonBuilder? builder;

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
    if (widget.still) {
      return GlassStill(icon: collectType.icon, size: widget.size);
    }
    final entries = [
      for (final type in CollectType.values)
        GlassMenuEntry(
          label: type.label,
          symbol: type == CollectType.none ? 'minus.circle' : type.symbol,
          selected: type == collectType,
          onPressed: () => _selectType(type),
        ),
    ];
    if (widget.builder case final builder?) {
      return GlassMenu(
        entries: entries,
        onOpen: widget.onOpen,
        onClose: widget.onClose,
        builder: (context, toggle) => builder(context, collectType, toggle),
      );
    }
    return GlassMenuButton(
      icon: collectType.icon,
      symbol: collectType.symbol,
      label: 'Library: ${collectType.label}',
      size: widget.size,
      onOpen: widget.onOpen,
      onClose: widget.onClose,
      entries: entries,
    );
  }
}
