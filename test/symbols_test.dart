import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/bean/widget/symbols.dart';

void main() {
  testWidgets('a drawn symbol keeps its size in a warning box', (tester) async {
    await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawRect(
          const Rect.fromLTWH(0, 0, 60, 54), Paint()..color = Colors.white);
      final image = await recorder.endRecording().toImage(60, 54);
      final png = (await image.toByteData(format: ui.ImageByteFormat.png))!
          .buffer
          .asUint8List();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SymbolStore.channel,
        (_) async => {for (final name in SF.names.values) name: png},
      );
      await SymbolStore.load();
    });

    await tester.pumpWidget(const MaterialApp(
      home: AlertDialog(
        icon: SFIcon(SF.warning),
        title: Text('Skip adding sources?'),
      ),
    ));

    final drawn = find.descendant(
        of: find.byType(SFIcon), matching: find.byType(CustomPaint));
    expect(tester.getSize(drawn).longestSide, lessThanOrEqualTo(24));
  });
}
