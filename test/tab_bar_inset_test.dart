import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/bean/widget/app_tab_bar.dart';

void main() {
  testWidgets('a page keeps its text field when the keyboard opens',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: TabBarInset(child: Material(child: TextField())),
    ));
    await tester.tap(find.byType(TextField));
    await tester.enterText(find.byType(TextField), 'https://example.com');
    final before = tester.state(find.byType(EditableText));

    tester.view.viewInsets = const FakeViewPadding(bottom: 900);
    addTearDown(tester.view.reset);
    await tester.pump();

    expect(tester.state(find.byType(EditableText)), same(before));
    expect(
        tester
            .widget<EditableText>(find.byType(EditableText))
            .focusNode
            .hasFocus,
        isTrue);
    expect(find.text('https://example.com'), findsOneWidget);
  });
}
