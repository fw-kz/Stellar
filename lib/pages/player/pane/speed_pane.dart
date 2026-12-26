import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:kazumi/pages/player/pane/pane.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:kazumi/pages/player/player_hud.dart';
import 'package:kazumi/utils/constants.dart';

/// How fast the video plays: any speed on the slider, the usual ones below it.
class SpeedPane extends StatelessWidget {
  const SpeedPane({super.key, required this.playerController});

  final PlayerController playerController;

  static const _usual = [0.75, 1.0, 1.25, 1.5, 2.0];

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final speed = playerController.playback.playerSpeed;
          return PanePage(
            title: 'Speed',
            children: [
              PaneSection(
                children: [
                  PaneSlider(
                    title: 'Playback speed',
                    value: speed,
                    min: defaultPlaySpeedList.first,
                    max: defaultPlaySpeedList.last,
                    step: 0.05,
                    rest: 1,
                    label: speedLabel,
                    onChanged: playerController.setPlaybackSpeed,
                  ),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      spacing: 7,
                      children: [
                        for (final usual in _usual)
                          Expanded(
                            child: _Pill(
                              label: speedLabel(usual),
                              selected: (speed - usual).abs() < 0.01,
                              onPressed: () {
                                HapticFeedback.selectionClick();
                                playerController.setPlaybackSpeed(usual);
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      );
}

class _Pill extends StatelessWidget {
  const _Pill({
    required this.label,
    required this.selected,
    required this.onPressed,
  });

  final String label;
  final bool selected;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      label: label,
      excludeSemantics: true,
      onTap: onPressed,
      child: Material(
        color: selected
            ? colors.onSurface
            : colors.onSurface.withValues(alpha: 0.12),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          child: SizedBox(
            height: 38,
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                textScaler: MediaQuery.textScalerOf(context)
                    .clamp(maxScaleFactor: 1.2),
                style: theme.textTheme.titleSmall?.copyWith(
                  color: selected ? colors.surface : colors.onSurface,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
