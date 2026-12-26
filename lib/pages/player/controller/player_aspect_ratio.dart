import 'package:flutter/material.dart';

enum PlayerAspectRatio {
  automatic(
    storageValue: 1,
    label: 'Auto',
    symbol: 'aspectratio',
    fit: BoxFit.contain,
  ),
  crop(
    storageValue: 2,
    label: 'Crop to fill',
    symbol: 'arrow.up.left.and.arrow.down.right',
    fit: BoxFit.cover,
  ),
  stretch(
    storageValue: 3,
    label: 'Stretch to fill',
    symbol: 'arrow.left.and.right',
    fit: BoxFit.fill,
  ),
  ratio4x3(
    storageValue: 4,
    label: '4:3',
    symbol: 'rectangle',
    fit: BoxFit.fill,
    frameAspectRatio: 4 / 3,
  );

  const PlayerAspectRatio({
    required this.storageValue,
    required this.label,
    required this.symbol,
    required this.fit,
    this.frameAspectRatio,
  });

  final int storageValue;
  final String label;

  /// SF Symbol name.
  final String symbol;
  final BoxFit fit;
  final double? frameAspectRatio;

  static PlayerAspectRatio fromStorageValue(int value) {
    return PlayerAspectRatio.values.firstWhere(
      (mode) => mode.storageValue == value,
      orElse: () => PlayerAspectRatio.automatic,
    );
  }
}
