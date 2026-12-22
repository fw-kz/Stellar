
enum SuperResolutionMode {
  off(
    storageValue: 1,
    label: 'Off',
  ),
  sharpen(
    storageValue: 4,
    label: 'Sharpen',
    description: 'Restores detail with Anime4K S at the original resolution',
  ),
  efficiency(
    storageValue: 2,
    label: 'Efficient',
    description: 'Anime4K S/M models, lighter on the device',
  ),
  quality(
    storageValue: 3,
    label: 'Quality',
    description: 'Anime4K VL model, needs a powerful device',
  );

  const SuperResolutionMode({
    required this.storageValue,
    required this.label,
    this.description,
  });

  final int storageValue;
  final String label;
  final String? description;

  static SuperResolutionMode fromStorageValue(int value) {
    return SuperResolutionMode.values.firstWhere(
      (mode) => mode.storageValue == value,
      orElse: () => SuperResolutionMode.off,
    );
  }
}
