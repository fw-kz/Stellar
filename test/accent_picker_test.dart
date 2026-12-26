import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/pages/settings/accent_picker_sheet.dart';

void main() {
  const blue = Color(0xFF0A84FF);

  Future<List<Color?>> open(WidgetTester tester) async {
    final picked = <Color?>[];
    await tester.pumpWidget(MaterialApp(
      home: Builder(
        builder: (context) => TextButton(
          onPressed: () async =>
              picked.add(await showAccentPicker(context, blue)),
          child: const Text('open'),
        ),
      ),
    ));
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    return picked;
  }

  Rect area(WidgetTester tester, String label) => tester.getRect(find
      .byWidgetPredicate((widget) =>
          widget is Semantics && widget.properties.label == label)
      .first);

  testWidgets('starts from the current colour and hands it back', (tester) async {
    final picked = await open(tester);
    expect(find.text('0A84FF'), findsOneWidget);
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    expect(picked, [blue]);
  });

  testWidgets('follows a finger without dragging the sheet away',
      (tester) async {
    final picked = await open(tester);
    final field = area(tester, 'Colour');
    final finger = await tester.startGesture(field.topCenter + const Offset(0, 2));
    await finger.moveTo(field.bottomLeft - const Offset(-1, 40));
    await tester.pump();
    await finger.moveTo(field.topLeft);
    await finger.up();
    await tester.pumpAndSettle();
    expect(area(tester, 'Colour'), field);
    expect(find.text('FF0000'), findsOneWidget);

    final bar = area(tester, 'Brightness');
    await tester.tapAt(bar.center);
    await tester.pump();
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    expect(picked.single!.r, closeTo(0.5, 0.01));
    expect(picked.single!.g, 0);
  });

  testWidgets('takes a typed colour code', (tester) async {
    final picked = await open(tester);
    await tester.enterText(find.byType(TextField), 'ff2d92');
    await tester.pump();
    expect(find.text('FF2D92'), findsOneWidget);
    await tester.tap(find.text('Use colour'));
    await tester.pumpAndSettle();
    expect(picked, [const Color(0xFFFF2D92)]);
  });

  testWidgets('changes nothing when dismissed', (tester) async {
    final picked = await open(tester);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(picked, [null]);
  });
}
