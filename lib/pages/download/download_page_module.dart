import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/app_tab_bar.dart';
import 'package:kazumi/pages/download/download_page.dart';
import 'package:kazumi/pages/download/download_controller.dart';

final downloadModule = createModule(
  path: '/download',
  register: (c) {
    c.route(
      '/',
      child: (context, state) => TabBarPage(
        child: DownloadPage(
          controller: inject<DownloadController>(),
        ),
      ),
    );
  },
);
