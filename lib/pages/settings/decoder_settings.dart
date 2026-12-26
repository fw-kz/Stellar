import 'package:flutter/material.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/bean/settings/settings_list.dart';

class DecoderSettings extends StatefulWidget {
  const DecoderSettings({super.key});

  @override
  State<DecoderSettings> createState() => _DecoderSettingsState();
}

class _DecoderSettingsState extends State<DecoderSettings> {
  static const _descriptions = {
    'videotoolbox': 'Apple\'s own decoder, the best choice for an iPhone',
    'videotoolbox-copy': 'Slower, for videos that show a wrong picture',
    'auto-safe': 'The player chooses',
    'auto-copy': 'The player chooses, slower',
  };

  late String _decoder = GStorage.getSetting(SettingsKeys.hardwareDecoder);

  @override
  Widget build(BuildContext context) {
    return SettingsDetailScaffold(
      large: true,
      title: const Text('Hardware decoder'),
      body: SettingsList(
        sections: [
          SettingsRadioSection<String>(
            title: const Text('Decoder'),
            bottomInfo: const Text(
                'A video that the decoder can\'t play falls back to software decoding.'),
            groupValue: _decoder,
            onChanged: (String? value) {
              if (value != null) {
                GStorage.putSetting<String>(
                    SettingsKeys.hardwareDecoder, value);
                setState(() {
                  _decoder = value;
                });
              }
            },
            tiles: [
              for (final MapEntry(key: decoder, value: name)
                  in hardwareDecodersList.entries)
                SettingsTile<String>.radioTile(
                  title: Text(name),
                  description: Text(_descriptions[decoder]!),
                  radioValue: decoder,
                ),
            ],
          ),
        ],
      ),
    );
  }
}
