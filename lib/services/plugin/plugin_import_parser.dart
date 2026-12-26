import 'dart:convert';

import 'package:kazumi/plugins/plugins.dart';
import 'package:kazumi/services/plugin/foreign_source.dart';
import 'package:kazumi/utils/encoding.dart';

class PluginImportParseResult {
  const PluginImportParseResult({
    required this.plugins,
    required this.failures,
    required this.duplicateCount,
  });

  final List<Plugin> plugins;
  final List<String> failures;
  final int duplicateCount;

  int get failureCount => failures.length;
}

class PluginImportParser {
  const PluginImportParser._();

  static final RegExp _ruleLinkPayloadPrefixPattern = RegExp(
    r'^[A-Za-z0-9+/_=%\-\s]+',
  );
  static final RegExp _whitespacePattern = RegExp(r'\s+');

  static PluginImportParseResult parse(String input) {
    final value = input.trim();
    if (value.isEmpty) {
      return const PluginImportParseResult(
        plugins: [],
        failures: ['Nothing to import'],
        duplicateCount: 0,
      );
    }

    final foreignLink = ForeignSource.link(value);
    if (foreignLink != null) {
      return PluginImportParseResult(
        plugins: const [],
        failures: [foreignLink.message],
        duplicateCount: 0,
      );
    }

    final parsed = <Plugin>[];
    final failures = <String>[];
    Object? jsonValue;
    var decodedAsJson = false;
    try {
      jsonValue = json.decode(value);
      decodedAsJson = true;
    } on FormatException {
      // Share links and text files are parsed below.
    }

    final foreignData = decodedAsJson ? ForeignSource.data(jsonValue) : null;
    if (foreignData != null) {
      failures.add(foreignData.message);
    } else if (decodedAsJson) {
      if (jsonValue is List) {
        for (var index = 0; index < jsonValue.length; index++) {
          _parseEntry(jsonValue[index], index + 1, parsed, failures);
        }
      } else {
        _parseEntry(jsonValue, 1, parsed, failures);
      }
    } else {
      final segments = findKazumiRuleLinkSegments(value).toList();
      if (segments.isEmpty) {
        failures.add('No valid JSON or kazumi:// source link found');
      } else {
        for (var index = 0; index < segments.length; index++) {
          final segment = segments[index];
          _parseRuleLinkSegment(
            segment.scheme,
            segment.rawPayload,
            index + 1,
            parsed,
            failures,
          );
        }
      }
    }

    final uniquePlugins = <String, Plugin>{};
    var duplicateCount = 0;
    for (final plugin in parsed) {
      final key = pluginNameKey(plugin.name);
      if (uniquePlugins.containsKey(key)) {
        duplicateCount++;
      }
      uniquePlugins[key] = plugin;
    }

    return PluginImportParseResult(
      plugins: List.unmodifiable(uniquePlugins.values),
      failures: List.unmodifiable(failures),
      duplicateCount: duplicateCount,
    );
  }

  static void _parseRuleLinkSegment(
    String scheme,
    String rawPayload,
    int index,
    List<Plugin> plugins,
    List<String> failures,
  ) {
    try {
      final entry = _decodeRuleEntry(scheme, rawPayload);
      _parseEntry(entry, index, plugins, failures);
    } catch (error) {
      failures.add('Item $index: $error');
    }
  }

  static Map<String, dynamic> _decodeRuleEntry(
    String scheme,
    String rawPayload,
  ) {
    final payload = _ruleLinkPayloadPrefixPattern
        .firstMatch(rawPayload)
        ?.group(0)
        ?.trimRight();
    if (payload == null || payload.isEmpty) {
      throw const FormatException('Missing payload in Kazumi rule link');
    }

    final candidates = <String>[payload];
    final whitespaceMatches = _whitespacePattern.allMatches(payload).toList();
    for (final whitespaceMatch in whitespaceMatches.reversed) {
      final candidate = payload.substring(0, whitespaceMatch.start).trimRight();
      if (candidate.isNotEmpty && candidate != candidates.last) {
        candidates.add(candidate);
      }
    }

    FormatException? firstError;
    for (final candidate in candidates) {
      try {
        final decoded = json.decode(kazumiBase64ToJson('$scheme$candidate'));
        if (decoded is Map) {
          return Map<String, dynamic>.from(decoded);
        }
        firstError ??=
            const FormatException('The source link must contain a JSON object');
      } on FormatException catch (error) {
        firstError ??= error;
        // Try a shorter prefix in case prose follows the rule link.
      }
    }
    throw firstError ?? const FormatException('Invalid Kazumi rule link');
  }

  static void _parseEntry(
    Object? entry,
    int index,
    List<Plugin> plugins,
    List<String> failures,
  ) {
    try {
      late final Plugin plugin;
      if (entry is Map) {
        plugin = Plugin.fromJson(Map<String, dynamic>.from(entry));
      } else if (entry is String) {
        final decoded = json.decode(kazumiBase64ToJson(entry));
        if (decoded is! Map) {
          throw const FormatException('The source link must contain a JSON object');
        }
        plugin = Plugin.fromJson(Map<String, dynamic>.from(decoded));
      } else {
        throw const FormatException('A source must be a JSON object or a kazumi:// link');
      }

      if (plugin.name.trim().isEmpty) {
        throw const FormatException('The source name can\'t be empty');
      }
      if (plugin.requiresNewerClient) {
        throw const FormatException('This source needs a newer version of the app');
      }
      plugins.add(plugin);
    } catch (error) {
      failures.add('Item $index: $error');
    }
  }
}
