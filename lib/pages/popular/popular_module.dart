import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/pages/history/history_controller.dart';
import 'package:kazumi/pages/popular/popular_page.dart';
import 'package:kazumi/services/player/history_playback_service.dart';
import 'package:kazumi/pages/popular/popular_controller.dart';

final popularModule = createModule(
  path: '/popular',
  register: (c) {
    c.route(
      '/',
      transition: TransitionType.none,
      child: (context, state) => PopularPage(
        controller: inject<PopularController>(),
        historyController: inject<HistoryController>(),
        playbackService: inject<HistoryPlaybackService>(),
      ),
    );
  },
);
