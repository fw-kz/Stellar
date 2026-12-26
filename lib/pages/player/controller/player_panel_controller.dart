// ignore_for_file: library_private_types_in_public_api

import 'package:mobx/mobx.dart';
import 'package:kazumi/pages/player/controller/player_aspect_ratio.dart';
import 'package:kazumi/pages/player/controller/player_models.dart';
import 'package:kazumi/services/player/colour_look.dart';

part 'player_panel_controller.g.dart';

class PlayerPanelController = _PlayerPanelController
    with _$PlayerPanelController;

abstract class _PlayerPanelController with Store {
  /// 视频比例
  @observable
  PlayerAspectRatio aspectRatioMode = PlayerAspectRatio.automatic;

  /// The colours of the picture.
  @observable
  ColourLook colour = ColourLook.original;

  /// What is open over the picture. The controls stay away until it closes.
  @observable
  PlayerPane? pane;

  // 视频亮度
  @observable
  double brightness = 0;

  // 播放器界面控制
  @observable
  bool lockPanel = false;
  @observable
  bool showVideoController = true;
  @observable
  bool showSeekTime = false;
  @observable
  bool seekCancelPending = false;
  @observable
  bool showBrightness = false;
  @observable
  bool showVolume = false;
  @observable
  bool showPlaySpeed = false;
  @observable
  bool brightnessSeeking = false;
  @observable
  bool volumeSeeking = false;
  int seekDirection = 0;
  @observable
  bool canHidePlayerPanel = true;

  @action
  void reset() {
    pane = null;
    lockPanel = false;
    showVideoController = true;
    showSeekTime = false;
    seekCancelPending = false;
    showBrightness = false;
    showVolume = false;
    showPlaySpeed = false;
    brightnessSeeking = false;
    volumeSeeking = false;
    seekDirection = 0;
    canHidePlayerPanel = true;
  }
}
