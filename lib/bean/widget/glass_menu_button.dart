import 'package:cupertino_native_better/cupertino_native_better.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/kazumi_menu.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class GlassMenuEntry {
  const GlassMenuEntry({
    required this.label,
    required this.symbol,
    required this.onPressed,
    this.selected = false,
    this.destructive = false,
  }) : isDivider = false;

  /// A line between two groups.
  const GlassMenuEntry.divider()
      : label = '',
        symbol = '',
        onPressed = null,
        selected = false,
        destructive = false,
        isDivider = true;

  final String label;

  /// SF Symbol name, shown in the native menu.
  final String symbol;
  final VoidCallback? onPressed;
  final bool selected;

  /// Shown in red.
  final bool destructive;
  final bool isDivider;
}

/// A round glass button that opens a menu. On iOS 26 and later both are the
/// system's, so the button itself opens out into the menu.
class GlassMenuButton extends StatelessWidget {
  const GlassMenuButton({
    super.key,
    required this.icon,
    required this.symbol,
    required this.label,
    required this.entries,
    this.size = 44,
    this.onOpen,
    this.onClose,
  });

  final IconData icon;
  final String symbol;
  final String label;
  final List<GlassMenuEntry> entries;
  final double size;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    if (GlassSupport.native) {
      return CNPopupMenuButton.icon(
        buttonIcon: CNSymbol(
          symbol,
          size: size * 0.41,
          weight: CNSymbolWeight.semibold,
        ),
        semanticLabel: label,
        size: size,
        tint: Theme.of(context).colorScheme.onSurface,
        autoHideOnModal: false,
        preserveTopToBottomOrder: true,
        onOpened: onOpen,
        onClosed: onClose,
        items: [
          for (final entry in entries)
            if (entry.isDivider)
              const CNPopupMenuDivider()
            else
              CNPopupMenuItem(
                label: entry.label,
                icon: CNSymbol(entry.symbol, size: 18),
                checked: entry.selected,
                isDestructive: entry.destructive,
                enabled: entry.onPressed != null,
              ),
        ],
        onSelected: (index) => entries[index].onPressed?.call(),
      );
    }
    return GlassMenu(
      entries: entries,
      onOpen: onOpen,
      onClose: onClose,
      builder: (context, toggle) => GlassPress(
        onPressed: toggle,
        label: label,
        child: Glass(
          child: SizedBox.square(
            dimension: size,
            child: SFIcon(
              icon,
              size: size * 0.52,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// A menu on a pane of glass drawn by the app: for older iPhones, and for
/// long lists, which would need a system button in every row.
class GlassMenu extends StatelessWidget {
  const GlassMenu({
    super.key,
    required this.entries,
    required this.builder,
    this.enabled = true,
    this.onOpen,
    this.onClose,
  });

  final List<GlassMenuEntry> entries;
  final KazumiMenuBuilder builder;
  final bool enabled;
  final VoidCallback? onOpen;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) => KazumiMenuButton(
        enabled: enabled,
        onOpen: onOpen,
        onClose: onClose,
        crossAxisUnconstrained: false,
        // The panel itself is the glass below.
        style: const MenuStyle(
          backgroundColor: WidgetStatePropertyAll(Colors.transparent),
          shadowColor: WidgetStatePropertyAll(Colors.transparent),
          elevation: WidgetStatePropertyAll(0),
          side: WidgetStatePropertyAll(BorderSide.none),
          padding: WidgetStatePropertyAll(EdgeInsets.all(6)),
          shape: WidgetStatePropertyAll(
            RoundedRectangleBorder(
              borderRadius: BorderRadius.all(Radius.circular(28)),
            ),
          ),
        ),
        menuChildren: [
          Glass(
            radius: 26,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: IntrinsicWidth(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final entry in entries)
                      if (entry.isDivider)
                        const Divider(height: 9, indent: 16, endIndent: 16)
                      else
                        KazumiMenuItem(
                          label: entry.label,
                          destructive: entry.destructive,
                          leadingIcon: SFIcon(
                            SF.check,
                            size: 20,
                            color: entry.selected
                                ? Theme.of(context).colorScheme.onSurface
                                : Colors.transparent,
                          ),
                          onPressed: entry.onPressed,
                        ),
                  ],
                ),
              ),
            ),
          ),
        ],
        builder: builder,
      );
}
