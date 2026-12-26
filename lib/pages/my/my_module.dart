import 'package:flutter/widgets.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/pages/my/my_controller.dart';
import 'package:kazumi/pages/my/my_page.dart';

Widget buildSettingsTab() => MyPage(controller: inject<MyController>());

final myModule = createModule(
  path: '/my',
  register: (c) {
    c.route(
      '/',
      transition: TransitionType.none,
      child: (context, state) => buildSettingsTab(),
    );
  },
);
