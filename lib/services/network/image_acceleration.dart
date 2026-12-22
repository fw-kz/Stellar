import 'package:kazumi/services/network/acceleration_mode.dart';
import 'package:kazumi/services/storage/storage.dart';

enum ImageAcceleration implements AccelerationMode {
  direct,
  ech,
  mirror;

  static ImageAcceleration get current =>
      values.asNameMap()[GStorage.getSetting(SettingsKeys.imageAcceleration)] ??
      ech;

  @override
  String get label => switch (this) {
    direct => 'Direct',
    ech => 'ECH',
    mirror => 'Mirror',
  };

  @override
  String get description => switch (this) {
    direct => 'Load original images',
    ech => 'Encrypted handshake (recommended)',
    mirror => 'Use an image mirror',
  };
}
