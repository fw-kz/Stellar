import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/app_tab_bar.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

void main() {
  late Directory directory;

  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    directory = await Directory.systemTemp.createTemp('starumi_settings_');
    PathProviderPlatform.instance = _TestPaths(directory.path);
    Hive.init(directory.path);
    await GStorage.init();
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  testWidgets('VoiceOver reads each settings row on its own', (tester) async {
    var opened = 0;
    await tester.pumpWidget(MaterialApp(
      home: Material(
        child: SettingsSection(
          title: const Text('Your own cloud storage'),
          bottomInfo: const Text('Through a server that you choose.'),
          tiles: [
            SettingsTile(
              title: const Text('WebDAV'),
              value: const Text('Not set up'),
              onPressed: (_) => opened++,
            ),
          ],
        ),
      ),
    ));

    expect(find.bySemanticsLabel('Your own cloud storage'), findsOneWidget);
    expect(find.bySemanticsLabel('WebDAV\nNot set up'), findsOneWidget);
    expect(find.bySemanticsLabel('Through a server that you choose.'),
        findsOneWidget);
    tester.semantics.tap(find.semantics.byLabel('WebDAV\nNot set up'));
    expect(opened, 1);
  });

  testWidgets('the tab bar follows a change between light and dark',
      (tester) async {
    final model = TabBarModel.instance;
    var told = 0;
    void listen() => told++;
    model.addListener(listen);
    addTearDown(() => model.removeListener(listen));
    Widget app(ThemeMode mode) => MaterialApp(
          theme: ThemeData.light(),
          darkTheme: ThemeData.dark(),
          themeMode: mode,
          builder: (_, child) => TabBarHost(child: child!),
          home: const SizedBox(),
        );

    await tester.pumpWidget(app(ThemeMode.dark));
    await tester.pumpAndSettle();
    expect(model.dark, isTrue);
    told = 0;
    await tester.pumpWidget(app(ThemeMode.light));
    await tester.pumpAndSettle();
    expect(model.dark, isFalse);
    expect(told, greaterThan(0));
  });
}

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);
  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;
}
