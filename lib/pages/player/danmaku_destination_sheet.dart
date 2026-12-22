import 'package:flutter/material.dart';

import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/bean/dialog/material_bottom_sheet.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';

enum DanmakuDestination {
  chatRoom,
  remoteDanmaku,
}

Future<DanmakuDestination?> showDanmakuDestinationSheet(BuildContext context) {
  return showAdaptiveBottomSheet<DanmakuDestination>(
    context: context,
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        MaterialBottomSheetHeader(
          title: 'Send to',
          onClose: () => Navigator.of(context).pop(),
        ),
        Flexible(
          child: SingleChildScrollView(
            padding: materialBottomSheetContentPadding,
            child: SplitListGroup(
              children: [
                Builder(
                  builder: (context) => ListTile(
                    statesController: SplitListRow.statesOf(context),
                    leading: const Icon(Icons.groups_rounded),
                    title: const Text('Watch Together chat'),
                    subtitle: const Text('Chat with friends in your room'),
                    onTap: () =>
                        Navigator.of(context).pop(DanmakuDestination.chatRoom),
                  ),
                ),
                Builder(
                  builder: (context) => ListTile(
                    statesController: SplitListRow.statesOf(context),
                    leading: const Icon(Icons.subtitles_outlined),
                    title: const Text('Live comments'),
                    subtitle: const Text('Send to the online comment service'),
                    onTap: () => Navigator.of(context)
                        .pop(DanmakuDestination.remoteDanmaku),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}
