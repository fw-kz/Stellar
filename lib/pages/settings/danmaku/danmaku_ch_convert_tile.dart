import 'package:flutter/material.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_dropdown_tile.dart';
import 'package:kazumi/modules/danmaku/danmaku_ch_convert.dart';
import 'package:kazumi/services/storage/storage.dart';

extension _ConversionLabel on DanmakuChConvert {
  String get label => switch (this) {
    DanmakuChConvert.none => 'Don\'t convert',
    DanmakuChConvert.simplified => 'To Simplified Chinese',
    DanmakuChConvert.traditional => 'To Traditional Chinese',
  };
}

class DanmakuChConvertTile extends StatefulWidget {
  const DanmakuChConvertTile({super.key});

  @override
  State<DanmakuChConvertTile> createState() => _DanmakuChConvertTileState();
}

class _DanmakuChConvertTileState extends State<DanmakuChConvertTile> {
  late final _settingsChanges = GStorage.watchSettings([
    SettingsKeys.danmakuChConvert,
  ]);
  bool _saving = false;

  Future<void> _selectMode(DanmakuChConvert mode) async {
    if (_saving) return;
    setState(() => _saving = true);
    try {
      await GStorage.putSetting(SettingsKeys.danmakuChConvert, mode.value);
    } catch (_) {
      if (mounted) {
        KazumiDialog.showToast(context: context, message: 'Couldn\'t save. Try again');
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder<void>(
      stream: _settingsChanges,
      builder: (context, _) {
        final mode = DanmakuChConvert.fromValue(
          GStorage.getSetting(SettingsKeys.danmakuChConvert),
        );
        return SettingsDropdownTile<DanmakuChConvert>(
          leading: Icons.translate_rounded,
          title: const Text('Chinese text conversion'),
          description: const Text('Applies the next time comments load online'),
          enabled: !_saving,
          value: mode,
          options: {
            for (final option in DanmakuChConvert.values) option: option.label,
          },
          onChanged: _selectMode,
        );
      },
    );
  }
}
