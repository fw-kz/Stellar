import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/utils/theme.dart';

void main() {
  test('every text style is San Francisco, Display from 20 points up', () {
    for (final brightness in Brightness.values) {
      final text = withAppleType(ThemeData(brightness: brightness)).textTheme;
      for (final style in [
        text.displayLarge,
        text.displayMedium,
        text.displaySmall,
        text.headlineLarge,
        text.headlineMedium,
        text.headlineSmall,
        text.titleLarge,
        text.titleMedium,
        text.titleSmall,
        text.bodyLarge,
        text.bodyMedium,
        text.bodySmall,
        text.labelLarge,
        text.labelMedium,
        text.labelSmall,
      ]) {
        expect(style!.fontFamily,
            style.fontSize! < 20 ? AppleFont.text : AppleFont.display);
        expect(style.fontFamilyFallback, isNull);
      }
    }
  });

  testWidgets('plain text, buttons and dialogs inherit it', (tester) async {
    await tester.pumpWidget(MaterialApp(
      theme: withAppleType(ThemeData()),
      home: Scaffold(
        appBar: AppBar(title: const Text('Title')),
        body: Column(children: [
          const Text('Body', style: TextStyle(fontSize: 13)),
          FilledButton(onPressed: () {}, child: const Text('Button')),
          const ListTile(title: Text('Tile'), subtitle: Text('Detail')),
          const TextField(decoration: InputDecoration(labelText: 'Label')),
        ]),
      ),
    ));
    for (final paragraph
        in tester.widgetList<RichText>(find.byType(RichText))) {
      expect(paragraph.text.style?.fontFamily,
          anyOf(AppleFont.text, AppleFont.display),
          reason: paragraph.text.toPlainText());
    }
  });

  test('no other font is named or bundled', () {
    final named = RegExp(r"fontFamily(Fallback)?:(?!\s*AppleFont\.)");
    for (final file in Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))) {
      expect(named.hasMatch(file.readAsStringSync()), isFalse,
          reason: file.path);
    }
    expect(File('pubspec.yaml').readAsStringSync(), isNot(contains('fonts:')));
  });
}
