import 'package:flutter/material.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/pages/player/controller/player_aspect_ratio.dart';
import 'package:kazumi/pages/player/pane/pane.dart';
import 'package:kazumi/pages/player/pane/speed_pane.dart';
import 'package:kazumi/pages/player/pane/upscaling_pane.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:kazumi/pages/player/player_hud.dart';
import 'package:kazumi/services/player/timed_shutdown_service.dart';

/// Everything that has no button of its own.
class OptionsPane extends StatelessWidget {
  const OptionsPane({
    super.key,
    required this.playerController,
    required this.onVideoDetails,
    required this.onWatchTogether,
    required this.onCast,
    required this.onTimerExpired,
    this.withPicture = false,
  });

  final PlayerController playerController;
  final VoidCallback onVideoDetails;
  final VoidCallback onWatchTogether;
  final VoidCallback onCast;
  final VoidCallback onTimerExpired;

  /// Also upscaling, speed and aspect ratio, for a player without room for
  /// their buttons.
  final bool withPicture;

  @override
  Widget build(BuildContext context) {
    final navigator = PaneNavigator.of(context);

    /// These open something of their own.
    VoidCallback leave(VoidCallback action) => () {
          navigator.close();
          action();
        };

    return PanePage(
      title: 'Options',
      children: [
        if (withPicture)
          Observer(
            builder: (context) => PaneSection(
              children: [
                PaneRow(
                  icon: SF.sparkles,
                  title: 'Upscaling',
                  note: playerController.playback.superResolutionMode.label,
                  leadsOn: true,
                  onPressed: () => navigator
                      .push(UpscalingPane(playerController: playerController)),
                ),
                PaneRow(
                  icon: SF.speed,
                  title: 'Speed',
                  note: speedLabel(playerController.playback.playerSpeed),
                  leadsOn: true,
                  onPressed: () => navigator
                      .push(SpeedPane(playerController: playerController)),
                ),
                PaneRow(
                  icon: SF.aspect,
                  title: 'Aspect ratio',
                  note: playerController.panel.aspectRatioMode.label,
                  leadsOn: true,
                  onPressed: () => navigator
                      .push(_AspectPage(playerController: playerController)),
                ),
              ],
            ),
          ),
        PaneSection(
          children: [
            PaneRow(
              icon: SF.info,
              title: 'Video details',
              leadsOn: true,
              onPressed: leave(onVideoDetails),
            ),
            _SleepTimerRow(
              onPressed: () =>
                  navigator.push(_SleepTimerPage(onExpired: onTimerExpired)),
            ),
            PaneRow(
              icon: SF.people,
              title: 'Watch Together',
              leadsOn: true,
              onPressed: leave(onWatchTogether),
            ),
          ],
        ),
        PaneSection(
          children: [
            PaneRow(
              icon: SF.cast,
              title: 'Cast',
              leadsOn: true,
              onPressed: leave(onCast),
            ),
            PaneRow(
              icon: SF.openOut,
              title: 'Apple player and AirPlay',
              leadsOn: true,
              onPressed: leave(playerController.launchExternalPlayer),
            ),
          ],
        ),
      ],
    );
  }
}

class _AspectPage extends StatelessWidget {
  const _AspectPage({required this.playerController});

  final PlayerController playerController;

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) => PanePage(
          title: 'Aspect ratio',
          children: [
            PaneSection(
              children: [
                for (final ratio in PlayerAspectRatio.values)
                  PaneRow(
                    title: ratio.label,
                    selected: ratio == playerController.panel.aspectRatioMode,
                    onPressed: () =>
                        playerController.panel.aspectRatioMode = ratio,
                  ),
              ],
            ),
          ],
        ),
      );
}

class _SleepTimerRow extends StatelessWidget implements PaneIconRow {
  const _SleepTimerRow({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: TimedShutdownService().remainingSecondsNotifier,
        builder: (context, left, _) => PaneRow(
          icon: SF.timer,
          title: 'Sleep timer',
          note: left > 0 ? TimedShutdownService().formatRemainingTime() : 'Off',
          leadsOn: true,
          onPressed: onPressed,
        ),
      );
}

class _SleepTimerPage extends StatelessWidget {
  const _SleepTimerPage({required this.onExpired});

  final VoidCallback onExpired;

  static const _usual = [15, 30, 60];

  @override
  Widget build(BuildContext context) {
    final timer = TimedShutdownService();
    return ValueListenableBuilder(
      valueListenable: timer.setMinutesNotifier,
      builder: (context, set, _) => PanePage(
        title: 'Sleep timer',
        children: [
          PaneSection(
            children: [
              PaneRow(
                title: 'Off',
                selected: set == 0,
                onPressed: timer.cancel,
              ),
              for (final minutes in _usual)
                PaneRow(
                  title: '$minutes minutes',
                  selected: set == minutes,
                  onPressed: () {
                    timer.start(minutes, onExpired: onExpired);
                    KazumiDialog.showToast(
                      message:
                          'Stopping in ${timer.formatMinutesToDisplay(minutes)}',
                    );
                  },
                ),
              PaneRow(
                title: 'Custom',
                note: set == 0 || _usual.contains(set)
                    ? null
                    : timer.formatMinutesToDisplay(set),
                selected: set != 0 && !_usual.contains(set),
                onPressed: () => TimedShutdownService.showCustomTimerDialog(
                  onExpired: onExpired,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
