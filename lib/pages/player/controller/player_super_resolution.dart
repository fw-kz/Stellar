import 'package:kazumi/utils/constants.dart';

/// How much work goes into a sharper picture. Every level but [off] redraws the
/// video at the size of the screen and sharpens the outlines.
enum SuperResolutionMode {
  off(
    storageValue: 1,
    label: 'Off',
  ),
  sharpen(
    storageValue: 4,
    label: 'Sharpen',
    description: 'Crisper outlines',
    shaders: mpvShadersSharpen,
  ),
  efficiency(
    storageValue: 2,
    label: 'Efficient',
    description: 'Sharper and larger',
    shaders: mpvShadersEfficient,
  ),
  quality(
    storageValue: 3,
    label: 'Quality',
    description: 'Best picture',
    shaders: mpvShadersQuality,
  );

  const SuperResolutionMode({
    required this.storageValue,
    required this.label,
    this.description,
    this.shaders = const [],
  });

  final int storageValue;
  final String label;
  final String? description;

  /// The files that draw this level, in the order they run.
  final List<String> shaders;

  bool get isOn => this != off;

  static SuperResolutionMode fromStorageValue(int value) {
    return SuperResolutionMode.values.firstWhere(
      (mode) => mode.storageValue == value,
      orElse: () => SuperResolutionMode.off,
    );
  }
}
