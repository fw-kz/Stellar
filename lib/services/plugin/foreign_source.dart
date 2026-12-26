/// A link or file made for a different app, with a message fit to show.
class ForeignSourceException extends FormatException {
  const ForeignSourceException(super.message);

  @override
  String toString() => message;
}

/// Recognises what other apps use, so people learn why it can't be added
/// instead of seeing a parsing error.
abstract final class ForeignSource {
  static const _own = 'Starumi only takes sources in the Kazumi format.';

  static const _schemes = {
    'aniyomi': 'Aniyomi',
    'anikku': 'Anikku',
    'tachiyomi': 'Mihon',
    'mihon': 'Mihon',
    'stremio': 'Stremio',
    'sora': 'Sora',
    'luna': 'Luna',
    'cloudstreamrepo': 'CloudStream',
    'cloudstreamapp': 'CloudStream',
    'dantotsu': 'Dantotsu',
    'mangayomi': 'Mangayomi',
    'anymex': 'AnymeX',
    'paperback': 'Paperback',
    'altstore': 'AltStore',
    'sidestore': 'SideStore',
  };

  static ForeignSourceException _madeFor(String app) => ForeignSourceException(
      'This was made for $app and can\'t work here. $_own');

  /// Null when [text] isn't a link to another app.
  static ForeignSourceException? link(String text) {
    final match = RegExp(r'^\s*([a-z][a-z0-9+.\-]*):(//)?', caseSensitive: false)
        .firstMatch(text);
    final scheme = match?.group(1)?.toLowerCase();
    if (scheme == null) return null;
    if (_schemes[scheme] case final app?) return _madeFor(app);
    if (match!.group(2) == null ||
        const {'http', 'https', 'kazumi'}.contains(scheme)) {
      return null;
    }
    return ForeignSourceException(
        'This link is made for another app ($scheme) and can\'t work here. '
        '$_own');
  }

  /// Null when [json] isn't a list or file another app would use.
  static ForeignSourceException? data(Object? json) {
    if (json is List) {
      final maps = json.whereType<Map>();
      if (maps.isEmpty) return null;
      // An index holds many entries of one kind, so the first ones tell.
      return maps.take(3).map(data).nonNulls.firstOrNull;
    }
    if (json is! Map || json.containsKey('searchURL')) return null;
    bool has(List<String> keys) => keys.every(json.containsKey);
    if (has(['pkg', 'apk'])) {
      return const ForeignSourceException(
          'This list is for Android apps such as Aniyomi and Mihon. Its '
          'sources are Android app files, which an iPhone can\'t run.');
    }
    if (has(['resources', 'types']) || has(['catalogs', 'id'])) {
      return _madeFor('Stremio');
    }
    if (has(['pluginLists', 'manifestVersion']) || has(['internalName'])) {
      return _madeFor('CloudStream');
    }
    if (has(['sourceName', 'scriptUrl'])) return _madeFor('Sora');
    if (has(['bundleIdentifier']) || has(['apps', 'identifier'])) {
      return _madeFor('AltStore');
    }
    return null;
  }
}
