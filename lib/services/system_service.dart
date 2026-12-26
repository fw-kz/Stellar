import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Screens and alerts that belong to iOS, see `StarumiNative.swift`.
abstract final class SystemService {
  static const _channel = MethodChannel('starumi/system');

  /// Shows Apple's colour picker. Null when it isn't available.
  static Future<Color?> pickColour(Color? current) async {
    try {
      final value = await _channel.invokeMethod<int>(
          'pickColour', current?.toARGB32());
      return value == null ? null : Color(value);
    } on MissingPluginException {
      return null;
    }
  }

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
