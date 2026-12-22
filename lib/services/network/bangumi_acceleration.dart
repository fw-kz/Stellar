import 'package:kazumi/services/network/acceleration_mode.dart';
import 'package:kazumi/services/storage/storage.dart';

enum BangumiAcceleration implements AccelerationMode {
  direct,
  ech,
  mirror;

  static BangumiAcceleration get current =>
      values.asNameMap()[GStorage.getSetting(
        SettingsKeys.bangumiAcceleration,
      )] ??
      (GStorage.getSetting(SettingsKeys.enableBangumiProxy) ? mirror : direct);

  @override
  String get label => switch (this) {
    direct => 'Direct',
    ech => 'ECH',
    mirror => 'Mirror',
  };

  @override
  String get description => switch (this) {
    direct => 'Use the official service',
    ech => 'Use an encrypted handshake',
    mirror => 'Use a mirror (default)',
  };
}
