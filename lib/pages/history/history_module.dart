import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/app_tab_bar.dart';
import 'package:kazumi/pages/history/history_page.dart';
import 'package:kazumi/pages/history/history_controller.dart';

final historyModule = createModule(
  path: '/history',
  register: (c) {
    c.route(
      '/',
      child: (context, state) => TabBarPage(
        child: HistoryPage(
          controller: inject<HistoryController>(),
        ),
      ),
    );
  },
);
