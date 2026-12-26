import 'package:flutter/widgets.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/app_tab_bar.dart';
import 'package:kazumi/pages/history/history_controller.dart';
import 'package:kazumi/pages/popular/category_page.dart';
import 'package:kazumi/pages/popular/discover_controller.dart';
import 'package:kazumi/pages/popular/episode_news.dart';
import 'package:kazumi/pages/popular/news_page.dart';
import 'package:kazumi/pages/popular/popular_page.dart';
import 'package:kazumi/pages/route_error_page.dart';
import 'package:kazumi/services/player/history_playback_service.dart';

Widget buildDiscoverTab() => PopularPage(
      controller: inject<DiscoverController>(),
      historyController: inject<HistoryController>(),
      playbackService: inject<HistoryPlaybackService>(),
      news: inject<EpisodeNews>(),
    );

final popularModule = createModule(
  path: '/popular',
  register: (c) {
    c.route(
      '/',
      transition: TransitionType.none,
      child: (context, state) => buildDiscoverTab(),
    );
  },
);

/// Pages opened from Discover, above the tabs.
final discoverModule = createModule(
  path: '/discover',
  register: (c) {
    c
      ..route(
        '/category',
        child: (context, state) {
          final args = state.arguments;
          return args is CategoryArgs
              ? TabBarPage(child: CategoryPage(args: args))
              : const RouteErrorPage(
                  message: 'This list can\'t be shown. Go back and try again.');
        },
      )
      ..route(
        '/news',
        child: (context, state) =>
            TabBarPage(child: NewsPage(news: inject<EpisodeNews>())),
      );
  },
);
