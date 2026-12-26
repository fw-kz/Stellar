import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/modules/download/download_module.dart';
import 'package:kazumi/modules/roads/road_module.dart';

String serverName(List<Road> roads, int index) {
  if (index < 0 || index >= roads.length) return 'No servers';
  final name = roads[index].name.trim();
  return name.isEmpty ? 'Server ${index + 1}' : name;
}

/// What the source calls an episode, counted from 1.
String episodeLabel(Road road, int episode) {
  final index = episode - 1;
  if (index >= 0 && index < road.identifier.length) {
    final name = road.identifier[index].trim();
    if (name.isNotEmpty) return name;
  }
  return 'Episode $episode';
}

int downloadPercent(DownloadEpisode? download) =>
    ((download?.progressPercent ?? 0).clamp(0, 1) * 100).round();

(IconData, Color) downloadStatusIcon(int status, ColorScheme colors) {
  return switch (status) {
    DownloadStatus.completed => (
        SF.checkFill,
        colors.primary,
      ),
    DownloadStatus.failed => (
        SF.alert,
        colors.error,
      ),
    DownloadStatus.paused => (
        SF.pauseCircle,
        colors.onSurfaceVariant,
      ),
    _ => (
        SF.clock,
        colors.onSurfaceVariant,
      ),
  };
}

String? downloadStatusLabel(int? status, DownloadEpisode? download) {
  return switch (status) {
    DownloadStatus.completed => 'Downloaded',
    DownloadStatus.downloading => 'Downloading ${downloadPercent(download)}%',
    DownloadStatus.failed => 'Download failed',
    DownloadStatus.paused => 'Download paused',
    DownloadStatus.pending => 'Waiting to download',
    DownloadStatus.resolving => 'Finding video',
    _ => null,
  };
}
