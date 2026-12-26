import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/pages/search/browse_art.dart';
import 'package:kazumi/pages/search/image_search_page.dart';
import 'package:kazumi/pages/search/search_controller.dart';
import 'package:kazumi/pages/search/search_page.dart';
import 'package:kazumi/utils/search_parser.dart';

void _provideSearchController(Scoped scoped) {
  scoped.add<SearchPageController>(SearchPageController.new);
}

final searchModule = createModule(
  path: '/search',
  register: (c) {
    c
      ..route(
        '/',
        transition: PageMotion.fade,
        provide: _provideSearchController,
        child: (context, state) => SearchPage(
          controller: context.read<SearchPageController>(),
          art: inject<BrowseArt>(),
          initialQuery: state.uri.queryParameters['query'] ?? '',
        ),
      )
      ..route(
        '/image',
        provide: _provideSearchController,
        child: (context, state) => ImageSearchPage(
          controller: context.read<SearchPageController>(),
        ),
      )
      ..route(
        '/:tag',
        provide: _provideSearchController,
        child: (context, state) => SearchPage(
          controller: context.read<SearchPageController>(),
          art: inject<BrowseArt>(),
          initialQuery: SearchParser.fromFilterState(SearchFilterState(
              tags: [Uri.decodeComponent(state['tag'] ?? '')])),
        ),
      );
  },
);
