import 'package:flutter/material.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/bean/widget/title_logo.dart';
import 'package:kazumi/modules/history/history_module.dart';

/// A wide card with the show's art, title and how far through it you are.
class ContinueCard extends StatelessWidget {
  const ContinueCard({super.key, required this.history, required this.onTap});

  final History history;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final item = history.bangumiItem;
    final banner = item.images['banner'] ?? '';
    return SizedBox(
      width: 268,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: Stack(
          fit: StackFit.expand,
          children: [
            NetworkImgLayer(
              src: banner.isEmpty ? item.images['large'] : banner,
              width: 268,
              height: 168,
            ),
            const DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Color(0xD9000000)],
                  stops: [0.35, 1],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TitleLogo(item: item, compact: true),
                  const SizedBox(height: 6),
                  Row(children: [
                    const SFIcon(SF.play,
                        size: 18, color: Colors.white),
                    const SizedBox(width: 4),
                    Text('Episode ${history.lastWatchEpisode}',
                        style: const TextStyle(
                            color: Color(0xCCFFFFFF), fontSize: 13)),
                  ]),
                ],
              ),
            ),
            Material(
              type: MaterialType.transparency,
              child: InkWell(onTap: onTap),
            ),
          ],
        ),
      ),
    );
  }
}
