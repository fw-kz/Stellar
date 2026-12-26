import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:kazumi/bean/widget/coloured.dart';
import 'package:kazumi/pages/player/controller/player_super_resolution.dart';
import 'package:kazumi/pages/player/pane/pane.dart';
import 'package:kazumi/pages/player/player_controller.dart';
import 'package:kazumi/services/player/colour_look.dart';
import 'package:kazumi/services/storage/storage.dart';

/// How sharp the picture is, and its colours.
class UpscalingPane extends StatefulWidget {
  const UpscalingPane({super.key, required this.playerController});

  final PlayerController playerController;

  @override
  State<UpscalingPane> createState() => _UpscalingPaneState();
}

class _UpscalingPaneState extends State<UpscalingPane> {
  /// What the last choice led to.
  String? _result;

  PlayerController get _player => widget.playerController;

  Future<void> _choose(SuperResolutionMode mode) async {
    unawaited(HapticFeedback.selectionClick());
    final screen = View.of(context).physicalSize;
    setState(() => _result = null);
    await GStorage.putSetting(
      SettingsKeys.defaultSuperResolutionMode,
      mode.storageValue,
    );
    await _player.setShader(mode);
    final result = await _player.playback.describeUpscaling(screen);
    if (!mounted || _player.playback.superResolutionMode != mode) return;
    setState(() => _result = result);
  }

  void _setColour(ColourLook look) => _player.panel.colour = look;

  void _keepColour() => unawaited(
        GStorage.putSetting(
          SettingsKeys.videoColour,
          _player.panel.colour.encode(),
        ),
      );

  Widget _slider(
    String title,
    int value,
    ColourLook Function(int value) changed,
  ) =>
      PaneSlider(
        title: title,
        value: value.toDouble(),
        min: -ColourLook.range.toDouble(),
        max: ColourLook.range.toDouble(),
        step: 1,
        origin: 0,
        rest: 0,
        label: (value) =>
            value > 0 ? '+${value.round()}' : '${value.round()}',
        onChanged: (value) => _setColour(changed(value.round())),
        onChangeEnd: _keepColour,
      );

  @override
  Widget build(BuildContext context) => Observer(
        builder: (context) {
          final mode = _player.playback.superResolutionMode;
          final look = _player.panel.colour;
          return PanePage(
            title: 'Upscaling',
            children: [
              PaneSection(
                children: [
                  for (final level in SuperResolutionMode.values)
                    PaneRow(
                      title: level.label,
                      note: level.description,
                      selected: level == mode,
                      onPressed: () => _choose(level),
                    ),
                ],
              ),
              AnimatedSize(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                alignment: Alignment.topLeft,
                child: _result == null
                    ? const SizedBox(width: double.infinity)
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(30, 0, 30, 14),
                        child: Text(
                          _result!,
                          style:
                              Theme.of(context).textTheme.bodySmall?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                        ),
                      ),
              ),
              if (Coloured.supported) ...[
                const SizedBox(height: 2),
                PaneHeading(
                  'Colour',
                  action: look.isAdjusted ? 'Reset' : null,
                  onAction: () {
                    _setColour(look.preset.look);
                    _keepColour();
                  },
                ),
                _Presets(
                  playerController: _player,
                  selected: look.preset,
                  onSelected: (preset) {
                    HapticFeedback.selectionClick();
                    _setColour(preset.look);
                    _keepColour();
                  },
                ),
                const SizedBox(height: 10),
                PaneSection(
                  children: [
                    _slider(
                      'Brightness',
                      look.brightness,
                      (value) => look.copyWith(brightness: value),
                    ),
                    _slider(
                      'Contrast',
                      look.contrast,
                      (value) => look.copyWith(contrast: value),
                    ),
                    _slider(
                      'Colour',
                      look.colour,
                      (value) => look.copyWith(colour: value),
                    ),
                    _slider(
                      'Warmth',
                      look.warmth,
                      (value) => look.copyWith(warmth: value),
                    ),
                  ],
                ),
              ],
            ],
          );
        },
      );
}

/// The picture on the screen in each of the presets.
class _Presets extends StatefulWidget {
  const _Presets({
    required this.playerController,
    required this.selected,
    required this.onSelected,
  });

  final PlayerController playerController;
  final ColourPreset selected;
  final ValueChanged<ColourPreset> onSelected;

  @override
  State<_Presets> createState() => _PresetsState();
}

class _PresetsState extends State<_Presets> {
  static const _size = 74.0;
  static const _gap = 10.0;
  static const _inset = 16.0;

  ui.Image? _picture;
  ScrollController? _scroll;

  @override
  void initState() {
    super.initState();
    unawaited(_load());
  }

  Future<void> _load() async {
    final picture = await widget.playerController.playback.smallPicture(
      // Three times as sharp as a point, for the finest screens.
      height: (_size * 3).round(),
    );
    if (!mounted) {
      picture?.dispose();
      return;
    }
    setState(() => _picture = picture);
  }

  @override
  void dispose() {
    _picture?.dispose();
    _scroll?.dispose();
    super.dispose();
  }

  /// Brings the chosen one into view, with others on both sides.
  ScrollController _controllerFor(double width) =>
      _scroll ??= ScrollController(
        initialScrollOffset: (widget.selected.index * (_size + _gap) -
                (width - _size) / 2 +
                _inset)
            .clamp(
              0.0,
              math.max(
                0.0,
                ColourPreset.values.length * (_size + _gap) -
                    _gap +
                    2 * _inset -
                    width,
              ),
            ),
      );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final text = MediaQuery.textScalerOf(context).scale(18);
    return SizedBox(
      height: _size + 12 + text,
      child: LayoutBuilder(
        builder: (context, constraints) => ListView.separated(
          controller: _controllerFor(constraints.maxWidth),
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: _inset),
          itemCount: ColourPreset.values.length,
          separatorBuilder: (_, _) => const SizedBox(width: _gap),
          itemBuilder: (context, index) {
            final preset = ColourPreset.values[index];
            final chosen = preset == widget.selected;
            return Semantics(
              button: true,
              selected: chosen,
              inMutuallyExclusiveGroup: true,
              label: preset.label,
              excludeSemantics: true,
              onTap: () => widget.onSelected(preset),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => widget.onSelected(preset),
                child: SizedBox(
                  width: _size,
                  child: Column(
                    children: [
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        width: _size,
                        height: _size,
                        padding: const EdgeInsets.all(3),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(19),
                          border: Border.all(
                            color:
                                chosen ? colors.primary : Colors.transparent,
                            width: 2.5,
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: _sample(preset),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        preset.label,
                        maxLines: 1,
                        style: theme.textTheme.labelMedium?.copyWith(
                          color: chosen
                              ? colors.onSurface
                              : colors.onSurface.withValues(alpha: 0.7),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _sample(ColourPreset preset) => Coloured(
        look: preset.look,
        child: _picture == null
            // Sky, skin and leaves, until there is a picture to show.
            ? const DecoratedBox(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Color(0xFF5B8FC7),
                      Color(0xFFE3B08F),
                      Color(0xFF5E8A5A),
                    ],
                  ),
                ),
                child: SizedBox.expand(),
              )
            : RawImage(
                image: _picture,
                fit: BoxFit.cover,
                width: double.infinity,
                height: double.infinity,
                filterQuality: FilterQuality.medium,
              ),
      );
}
