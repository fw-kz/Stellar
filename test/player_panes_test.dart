import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_ce/hive.dart';
import 'package:kazumi/bean/widget/pane.dart';
import 'package:kazumi/modules/roads/road_module.dart';
import 'package:kazumi/pages/player/controller/player_models.dart';
import 'package:kazumi/pages/player/controller/player_panel_controller.dart';
import 'package:kazumi/pages/player/pane/episodes_pane.dart';
import 'package:kazumi/pages/player/pane/player_pane_host.dart';
import 'package:kazumi/pages/player/player_hud.dart';
import 'package:kazumi/pages/player/player_progress_bar.dart';
import 'package:kazumi/pages/video/video_controller.dart';
import 'package:kazumi/services/player/colour_look.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';

Future<void> _pump(WidgetTester tester, Widget child,
    {Size size = const Size(400, 400)}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(home: Scaffold(body: child)));
}

/// Counts its taps, to see whether it is still the same one.
class _Counter extends StatefulWidget {
  const _Counter();

  @override
  State<_Counter> createState() => _CounterState();
}

class _CounterState extends State<_Counter> {
  int _taps = 0;

  @override
  Widget build(BuildContext context) => TextButton(
        onPressed: () => setState(() => _taps++),
        child: Text('tapped $_taps'),
      );
}

void main() {
  late Directory directory;

  // The panes wear the accent colour from the settings.
  setUpAll(() async {
    TestWidgetsFlutterBinding.ensureInitialized();
    directory = await Directory.systemTemp.createTemp('starumi_panes_');
    PathProviderPlatform.instance = _TestPaths(directory.path);
    Hive.init(directory.path);
    await GStorage.init();
  });

  tearDownAll(() async {
    await Hive.close();
    await directory.delete(recursive: true);
  });

  group('a pane', () {
    testWidgets('keeps the page before as it was left', (tester) async {
      var closed = 0;
      await _pump(
        tester,
        PaneNavigator(
          onClose: () => closed++,
          child: Builder(
            builder: (context) => PanePage(
              title: 'First',
              children: [
                const _Counter(),
                PaneRow(
                  title: 'More',
                  leadsOn: true,
                  onPressed: () => PaneNavigator.of(context)
                      .push(const PanePage(title: 'Second', children: [])),
                ),
              ],
            ),
          ),
        ),
      );
      expect(find.bySemanticsLabel('Back'), findsNothing);
      await tester.tap(find.text('tapped 0'));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsOneWidget);
      expect(find.text('First'), findsNothing);

      await tester.tap(find.bySemanticsLabel('Back'));
      await tester.pumpAndSettle();
      expect(find.text('Second'), findsNothing);
      expect(find.text('tapped 1'), findsOneWidget);
      await tester.tap(find.bySemanticsLabel('Close'));
      expect(closed, 1);
    });

    testWidgets('closes with a tap beside it', (tester) async {
      final panel = PlayerPanelController();
      await _pump(
        tester,
        PlayerPaneHost(
          panel: panel,
          builder: (pane) => PanePage(title: pane.name, children: const []),
        ),
        size: const Size(900, 430),
      );
      panel.pane = PlayerPane.speed;
      await tester.pumpAndSettle();
      expect(find.text('speed'), findsOneWidget);
      await tester.tapAt(const Offset(100, 100));
      await tester.pumpAndSettle();
      expect(panel.pane, isNull);
      expect(find.text('speed'), findsNothing);
    });

    testWidgets('is forgotten when the player goes away', (tester) async {
      final panel = PlayerPanelController();
      await _pump(
        tester,
        PlayerPaneHost(
          panel: panel,
          builder: (pane) => PanePage(title: pane.name, children: const []),
        ),
        size: const Size(900, 430),
      );
      panel.pane = PlayerPane.episodes;
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(tester.takeException(), isNull);
      expect(panel.pane, isNull);
    });
  });

  group('the episodes', () {
    Road road(String name, int count) => Road(
          name: name,
          data: [for (var i = 1; i <= count; i++) 'https://$name.test/$i'],
          identifier: [for (var i = 1; i <= count; i++) 'Episode $i'],
        );

    Future<List<(int, int)>> open(WidgetTester tester, List<Road> roads,
        VideoEpisodeSelection playing) async {
      final chosen = <(int, int)>[];
      await _pump(
        tester,
        PaneNavigator(
          onClose: () {},
          child: EpisodesPane(
            title: 'A show',
            roads: roads,
            playing: playing,
            downloads: const {},
            onSelected: (episode, road) => chosen.add((episode, road)),
          ),
        ),
        size: const Size(348, 400),
      );
      return chosen;
    }

    testWidgets('open at the one that plays', (tester) async {
      final chosen = await open(tester, [road('one', 24)],
          const VideoEpisodeSelection(episode: 15, road: 0));
      expect(find.text('24 episodes').hitTestable(), findsNothing);
      expect(find.text('Episode 15').hitTestable(), findsOneWidget);
      expect(find.text('Playing'), findsOneWidget);
      await tester.tap(find.text('Episode 16'));
      expect(chosen, [(16, 0)]);
    });

    testWidgets('come fifty at a time', (tester) async {
      final chosen = await open(tester, [road('one', 120)],
          const VideoEpisodeSelection(episode: 2, road: 0));
      expect(find.text('Episode 2').hitTestable(), findsOneWidget);
      await tester.tap(find.textContaining('51'));
      await tester.pumpAndSettle();
      expect(find.text('Playing'), findsNothing);
      await tester.tap(find.text('Episode 51'));
      expect(chosen, [(51, 0)]);
    });

    testWidgets('can come from another server', (tester) async {
      final chosen = await open(
          tester,
          [road('one', 3), road('two', 4)],
          const VideoEpisodeSelection(episode: 2, road: 0));
      expect(find.text('3 episodes'), findsOneWidget);
      await tester.tap(find.text('Server'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('two'));
      await tester.pumpAndSettle();
      expect(find.text('4 episodes'), findsOneWidget);
      expect(find.text('Playing'), findsNothing);
      await tester.tap(find.text('Episode 2'));
      expect(chosen, [(2, 1)]);
    });
  });

  testWidgets('a slider moves with the finger from wherever it was put down',
      (tester) async {
    final values = <double>[];
    var ended = 0;
    var value = 1.0;
    await _pump(
      tester,
      Center(
        child: StatefulBuilder(
          builder: (context, setState) => PaneSlider(
            title: 'Speed',
            value: value,
            min: 0.5,
            max: 3,
            step: 0.05,
            rest: 1,
            label: speedLabel,
            onChanged: (next) => setState(() {
              value = next;
              values.add(next);
            }),
            onChangeEnd: () => ended++,
          ),
        ),
      ),
    );
    // Put down far from the thumb, which stays where it is.
    final finger = await tester
        .startGesture(tester.getCenter(find.byType(PaneSlider)));
    await tester.pump();
    expect(values, isEmpty);
    await finger.moveBy(const Offset(65, 0));
    await tester.pump();
    // The track is 326 points long and stands for 2.5.
    expect(value, closeTo(1.5, 0.051));
    expect(find.text(speedLabel(value)), findsOneWidget);
    // Close to normal speed it stops at exactly that.
    await finger.moveBy(const Offset(-61, 0));
    await tester.pump();
    expect(value, 1);
    await finger.up();
    expect(ended, 1);
  });

  testWidgets('the timeline follows the finger and seeks when it lifts',
      (tester) async {
    final calls = <String>[];
    await _pump(
      tester,
      Center(
        child: PlayerProgressBar(
          progress: const Duration(minutes: 5),
          buffered: const Duration(minutes: 6),
          total: const Duration(minutes: 20),
          onDragStart: () => calls.add('start'),
          onDragUpdate: (at) => calls.add('at ${at.inMinutes}'),
          onDragEnd: (cancelled) => calls.add('end $cancelled'),
          onSeek: (at) => calls.add('seek'),
        ),
      ),
    );
    expect(find.text('5:00'), findsOneWidget);
    final centre = tester.getCenter(find.byType(PlayerProgressBar));
    final finger = await tester.startGesture(centre);
    await finger.moveBy(const Offset(30, 0));
    await finger.moveBy(const Offset(-30, 0));
    await tester.pump();
    expect(calls.first, 'start');
    expect(calls.last, anyOf('at 9', 'at 10'));
    await finger.up();
    expect(calls.last, 'end false');
    expect(calls, isNot(contains('seek')));
  });

  test('times and speeds are written as Apple does', () {
    expect(clock(const Duration(seconds: 65)), '1:05');
    expect(clock(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
    expect(speedLabel(1), '1×');
    expect(speedLabel(1.25), '1.25×');
    expect(speedLabel(1.5), '1.5×');
  });

  group('a colour look', () {
    test('is stored with its sliders', () {
      for (final preset in ColourPreset.values) {
        final look = preset.look.copyWith(brightness: -7, warmth: 50);
        expect(ColourLook.decode(look.encode()), look);
        expect(ColourLook.decode(preset.look.encode()).isAdjusted, isFalse);
      }
    });

    test('is the original for anything it can\'t read', () {
      for (final text in ['', 'nothing 1 2 3 4', 'vivid', 'vivid 1 2 x 4']) {
        expect(ColourLook.decode(text).isOriginal, isTrue, reason: text);
      }
      expect(ColourLook.decode('vivid 0 900 0 -900').contrast, 50);
    });

    test('leaves the picture alone only as the original', () {
      expect(ColourPreset.original.look.isOriginal, isTrue);
      for (final preset in ColourPreset.values.skip(1)) {
        expect(preset.look.isOriginal, isFalse);
        expect(preset.look.uniforms, hasLength(9));
      }
    });
  });
}

class _TestPaths extends PathProviderPlatform {
  _TestPaths(this.path);

  final String path;

  @override
  Future<String?> getApplicationSupportPath() async => path;

  @override
  Future<String?> getApplicationDocumentsPath() async => path;

  @override
  Future<String?> getTemporaryPath() async => path;
}
