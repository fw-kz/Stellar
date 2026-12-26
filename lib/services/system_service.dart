import 'package:flutter/services.dart';

/// Episode alerts, which belong to iOS. See `StarumiNative.swift`.
abstract final class SystemService {
  static const _channel = MethodChannel('starumi/system');

  /// Asks to send alerts; false when the person says no.
  static Future<bool> allowAlerts() async {
    try {
      return await _channel.invokeMethod<bool>('allowAlerts') ?? false;
    } on MissingPluginException {
      return false;
    }
  }

  /// Replaces every waiting alert.
  static Future<void> scheduleAlerts(List<EpisodeAlert> alerts) async {
    try {
      await _channel.invokeMethod<void>('scheduleAlerts', [
        for (final alert in alerts)
          {
            'id': alert.id,
            'title': alert.title,
            'body': alert.body,
            'time': alert.time.millisecondsSinceEpoch ~/ 1000,
          },
      ]);
    } on MissingPluginException {
      // Tests.
    }
  }
}

class EpisodeAlert {
  const EpisodeAlert({
    required this.id,
    required this.title,
    required this.body,
    required this.time,
  });

  final String id;
  final String title;
  final String body;
  final DateTime time;
}
