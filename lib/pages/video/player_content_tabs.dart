import 'package:flutter/material.dart';

import 'package:kazumi/pages/video/player_panel_layout.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class PlayerContentTabs extends StatelessWidget {
  const PlayerContentTabs({
    super.key,
    required this.controller,
    required this.onEpisodesSelected,
    this.onClose,
  });

  final TabController controller;
  final VoidCallback onEpisodesSelected;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final hasClose = onClose != null;

    // Episode discussions came from Bangumi, so only the episode list is left.
    if (!hasClose) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (context, constraints) {
        final gutter = playerPanelGutter(constraints.maxWidth);
        return Material(
          color: colors.surface,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              gutter,
              12,
              hasClose ? 12 : gutter,
              8,
            ),
            child: Row(
              children: [
                const Spacer(),
                if (hasClose) ...[
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    tooltip: 'Close panel',
                    onPressed: onClose,
                    style: IconButton.styleFrom(
                      minimumSize: const Size(40, 40),
                      tapTargetSize: MaterialTapTargetSize.padded,
                      backgroundColor: colors.surfaceContainer,
                      foregroundColor: colors.onSurfaceVariant,
                    ),
                    icon: const SFIcon(SF.close, size: 20),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}
