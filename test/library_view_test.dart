import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/bean/card/poster_tile.dart';
import 'package:kazumi/bean/widget/genre_pill.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/modules/collect/collect_layout.dart';
import 'package:kazumi/modules/collect/collect_module.dart';
import 'package:kazumi/modules/collect/collect_type.dart';
import 'package:kazumi/pages/collect/collect_library_view.dart';

CollectedBangumi _show(int id, String name, CollectType type) =>
    CollectedBangumi(
      BangumiItem.fromJson({
        'id': id,
        'name': name,
        'date': '2025-10-01',
        'images': <String, String>{},
        'rating': {'score': 8.0},
      }),
      DateTime(2026, 1, 10 - id),
      type.value,
    );

final _shows = [
  _show(1, 'Garden', CollectType.watching),
  _show(2, 'River', CollectType.planToWatch),
  _show(3, 'Lantern', CollectType.watching),
];

class _Host extends StatefulWidget {
  const _Host({required this.shows, required this.changes});

  final List<CollectedBangumi> shows;
  final List<(int, CollectType)> changes;

  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  CollectLayout _layout = CollectLayout.list;

  @override
  Widget build(BuildContext context) => CollectLibraryView(
        entries: widget.shows,
        ratingOf: (item) => '★ ${item.ratingScore}',
        onOpen: (_) {},
        onChangeType: (item, type) => widget.changes.add((item.id, type)),
        canEdit: (_) => true,
        layout: _layout,
        onLayoutChanged: (layout) => setState(() => _layout = layout),
        onSync: () {},
      );
}

void main() {
  late List<(int, CollectType)> changes;

  Future<void> pump(WidgetTester tester,
      [List<CollectedBangumi>? shows]) async {
    tester.view
      ..physicalSize = const Size(390, 844)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    changes = [];
    await tester.pumpWidget(MaterialApp(
      home: _Host(shows: shows ?? _shows, changes: changes),
    ));
    await tester.pumpAndSettle();
  }

  String selected(WidgetTester tester) => tester
      .widgetList<GenrePill>(find.byType(GenrePill))
      .singleWhere((pill) => pill.selected)
      .label;

  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(find.bySemanticsLabel('Library options'));
    await tester.pumpAndSettle();
    await tester.tap(find.text(label));
    await tester.pumpAndSettle();
  }

  testWidgets('The capsules and a swipe choose what is listed',
      (tester) async {
    await pump(tester);
    expect(selected(tester), 'All');
    expect(find.text('3 titles'), findsOneWidget);
    expect(find.text('Plan to watch  ·  2025  ·  ★ 8.0'), findsOneWidget);

    await tester.tap(find.text('Watching'));
    await tester.pumpAndSettle();
    expect(find.text('River'), findsNothing);
    expect(find.text('2 titles'), findsOneWidget);
    // The capsule already says it.
    expect(find.text('2025  ·  ★ 8.0'), findsNWidgets(2));

    await tester.flingFrom(
        const Offset(300, 600), const Offset(-200, 0), 1000);
    await tester.pumpAndSettle();
    expect(selected(tester), 'Plan to watch');
    expect(find.text('River'), findsOneWidget);
    expect(find.text('Garden'), findsNothing);
    expect(find.text('1 title'), findsOneWidget);
  });

  testWidgets('Search opens under the title and closes again',
      (tester) async {
    await pump(tester);
    expect(find.byType(TextField), findsNothing);
    await tester.tap(find.bySemanticsLabel('Search library'));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.enterText(find.byType(TextField), 'gar');
    await tester.pumpAndSettle();
    expect(find.text('Garden'), findsOneWidget);
    expect(find.text('Lantern'), findsNothing);
    await tester.enterText(find.byType(TextField), 'nothing like it');
    await tester.pumpAndSettle();
    expect(find.text('No results'), findsOneWidget);

    await tester.tap(find.bySemanticsLabel('Close search'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('3 titles'), findsOneWidget);
  });

  testWidgets('The menu changes the layout and the order', (tester) async {
    await pump(tester);
    double top(String name) => tester.getTopLeft(find.text(name)).dy;
    expect(top('Garden'), lessThan(top('River')));
    expect(top('River'), lessThan(top('Lantern')));

    await choose(tester, 'Title');
    expect(top('Garden'), lessThan(top('Lantern')));
    expect(top('Lantern'), lessThan(top('River')));

    await choose(tester, 'Grid');
    expect(find.byType(PosterTile), findsNWidgets(3));
    expect(top('Garden'), top('River'));
  });

  testWidgets('A show can be moved to another category or taken out',
      (tester) async {
    await pump(tester);
    final manage = find.byTooltip('Manage River · Plan to watch');
    Future<void> pick(String label) async {
      await tester.tap(manage);
      await tester.pumpAndSettle();
      await tester.tap(find.widgetWithText(MenuItemButton, label));
      await tester.pumpAndSettle();
    }

    await pick('Plan to watch');
    expect(changes, isEmpty);
    await pick('Watched');
    await pick('Remove from library');
    expect(changes, [(2, CollectType.watched), (2, CollectType.none)]);
  });

  testWidgets('A tap on the clock goes back to the top', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    tester.view.padding = const FakeViewPadding(top: 59);
    await pump(tester, [
      for (var i = 1; i < 30; i++) _show(i, 'Show $i', CollectType.watching),
    ]);
    await tester.drag(find.text('Show 4'), const Offset(0, -500));
    await tester.pumpAndSettle();
    expect(find.text('Show 1'), findsNothing);

    await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
      SystemChannels.statusBar.name,
      SystemChannels.statusBar.codec
          .encodeMethodCall(const MethodCall('handleScrollToTop')),
      (_) {},
    );
    await tester.pumpAndSettle();
    expect(find.text('Show 1'), findsOneWidget);
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('Says why there is nothing to see', (tester) async {
    await pump(tester, []);
    expect(find.text('Your library is empty'), findsOneWidget);
    await pump(tester);
    await tester.ensureVisible(find.text('Dropped'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dropped'));
    await tester.pumpAndSettle();
    expect(find.text('Nothing dropped'), findsOneWidget);
    expect(find.text('Shows you drop appear here.'), findsOneWidget);
  });
}
