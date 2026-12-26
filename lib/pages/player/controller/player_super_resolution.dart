enum SuperResolutionMode {
  off(
    storageValue: 1,
    label: 'Off',
  ),
  sharpen(
    storageValue: 4,
    label: 'Sharpen',
    description: 'Cleans up the lines without enlarging the picture',
  ),
  efficiency(
    storageValue: 2,
    label: 'Efficient',
    description: 'Redraws the picture at the size of your screen',
    enlarges: true,
  ),
  quality(
    storageValue: 3,
    label: 'Quality',
    description: 'Does the same with a larger model, for a powerful iPhone',
    enlarges: true,
  );

  const SuperResolutionMode({
    required this.storageValue,
    required this.label,
    this.description,
    this.enlarges = false,
  });

  final int storageValue;
  final String label;
  final String? description;

  /// Whether the picture is made larger, instead of only cleaner.
  final bool enlarges;

  static SuperResolutionMode fromStorageValue(int value) {
    return SuperResolutionMode.values.firstWhere(
      (mode) => mode.storageValue == value,
      orElse: () => SuperResolutionMode.off,
    );
  }
}
