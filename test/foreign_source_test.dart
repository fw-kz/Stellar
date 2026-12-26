import 'package:flutter_test/flutter_test.dart';
import 'package:kazumi/request/apis/plugin_catalog_api.dart';
import 'package:kazumi/services/plugin/foreign_source.dart';
import 'package:kazumi/services/plugin/plugin_import_parser.dart';

void main() {
  test('explains that Android extension lists cannot work', () {
    const raw = '[{"name":"Demo","pkg":"eu.demo","apk":"demo.apk","lang":"en"}]';
    expect(
      () => PluginCatalogApi.parsePluginList(raw),
      throwsA(isA<ForeignSourceException>()
          .having((e) => e.message, 'message', contains('Android'))),
    );
    expect(PluginImportParser.parse(raw).failures.single, contains('Android'));
  });

  test('names the app a pasted link belongs to', () {
    expect(PluginImportParser.parse('stremio://demo/manifest.json').failures,
        [contains('Stremio')]);
    expect(PluginImportParser.parse('someapp://add?url=x').failures.single,
        contains('someapp'));
  });

  test('leaves the app\'s own links and lists alone', () {
    expect(ForeignSource.link('kazumi://abc'), isNull);
    expect(ForeignSource.link('https://example.com/index.json'), isNull);
    expect(ForeignSource.link('note: a kazumi link'), isNull);
    expect(
      ForeignSource.data([
        {'name': 'Demo', 'version': '1', 'author': 'a', 'useNativePlayer': true}
      ]),
      isNull,
    );
    expect(ForeignSource.data({'name': 'Demo', 'searchURL': 'x'}), isNull);
  });
}
