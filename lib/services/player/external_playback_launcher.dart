import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/services/player/external_player.dart';

class ExternalPlaybackLauncher {
  final String Function() videoUrl;
  final String Function() referer;

  ExternalPlaybackLauncher({
    required this.videoUrl,
    required this.referer,
  });

  Future<void> launch() async {
    final opened =
        await ExternalPlayer.launchUrlWithReferer(videoUrl(), referer());
    KazumiDialog.showToast(
      message:
          opened ? 'Opening Apple\'s player' : 'Couldn\'t open Apple\'s player',
    );
  }
}
