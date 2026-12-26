import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/settings/settings_dropdown_tile.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/settings/theme_provider.dart';
import 'package:kazumi/bean/widget/app_tab_bar.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/pages/settings/accent_picker_sheet.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/theme.dart';

/// Ready-made accents, Apple's own system colours.
const _accents = <(String, Color)>[
  ('Red', Color(0xFFFF453A)),
  ('Orange', Color(0xFFFF9F0A)),
  ('Yellow', Color(0xFFFFD60A)),
  ('Green', Color(0xFF30D158)),
  ('Teal', Color(0xFF40C8E0)),
  ('Blue', Color(0xFF0A84FF)),
  ('Indigo', Color(0xFF5E5CE6)),
  ('Purple', Color(0xFFBF5AF2)),
  ('Pink', Color(0xFFFF375F)),
];

class ThemeSettingsPage extends StatefulWidget {
  const ThemeSettingsPage({super.key});

  @override
  State<ThemeSettingsPage> createState() => _ThemeSettingsPageState();
}

class _ThemeSettingsPageState extends State<ThemeSettingsPage> {
  late final ThemeProvider _themes = context.read<ThemeProvider>();

  void _rebuildThemes() {
    _themes.setTheme(
      buildAppTheme(Brightness.light),
      buildAppTheme(Brightness.dark),
    );
    TabBarModel.instance.refresh();
    if (mounted) setState(() {});
  }

  Future<void> _setMode(String mode) async {
    await GStorage.putSetting(SettingsKeys.themeMode, mode);
    _themes.setThemeMode(switch (mode) {
      'dark' => ThemeMode.dark,
      'light' => ThemeMode.light,
      _ => ThemeMode.system,
    });
    TabBarModel.instance.refresh();
    if (mounted) setState(() {});
  }

  Future<void> _setAccent(Color? color) async {
    await GStorage.putSetting(SettingsKeys.themeColor,
        color?.toARGB32().toRadixString(16) ?? 'default');
    _rebuildThemes();
  }

  Future<void> _pickAccent() async {
    final picked =
        await showAccentPicker(context, chosenAccent() ?? _accents[5].$2);
    if (picked != null) await _setAccent(picked);
  }

  @override
  Widget build(BuildContext context) {
    final trueBlack = GStorage.getSetting(SettingsKeys.oledEnhance);
    return SettingsDetailScaffold(
      large: true,
      title: const Text('Appearance'),
      body: SettingsList(
        sections: [
          SettingsSection(
            title: const Text('Display'),
            tiles: [
              SettingsDropdownTile<String>(
                leading: SF.moon,
                title: const Text('Theme'),
                value: GStorage.getSetting(SettingsKeys.themeMode),
                fallbackLabel: 'System',
                options: const {
                  'system': 'System',
                  'light': 'Light',
                  'dark': 'Dark',
                },
                onChanged: _setMode,
              ),
              SettingsTile.switchTile(
                leading: SF.contrast,
                title: const Text('True black'),
                initialValue: trueBlack,
                onToggle: (value) async {
                  await GStorage.putSetting(
                      SettingsKeys.oledEnhance, value ?? !trueBlack);
                  _rebuildThemes();
                },
              ),
            ],
          ),
          SettingsSection(
            title: const Text('Accent colour'),
            bottomInfo: const Text(
                'Tints the glass, the selected tab, buttons and switches. '
                'A show\'s page uses the colours of its cover instead.'),
            tiles: [
              _AccentGrid(
                selected: chosenAccent(),
                onSelected: _setAccent,
                onCustom: _pickAccent,
              ),
            ],
          ),
          SettingsSection(
            title: const Text('Tab bar'),
            tiles: [
              SettingsTile.switchTile(
                leading: SF.title,
                title: const Text('Show names under icons'),
                initialValue: GStorage.getSetting(SettingsKeys.showTabLabels),
                onToggle: (value) async {
                  await GStorage.putSetting(
                    SettingsKeys.showTabLabels,
                    value ??
                        !GStorage.getSetting(SettingsKeys.showTabLabels),
                  );
                  TabBarModel.instance.refresh();
                  if (mounted) setState(() {});
                },
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _AccentGrid extends StatelessWidget {
  const _AccentGrid({
    required this.selected,
    required this.onSelected,
    required this.onCustom,
  });

  final Color? selected;
  final ValueChanged<Color?> onSelected;
  final VoidCallback onCustom;

  @override
  Widget build(BuildContext context) {
    final custom =
        selected != null && !_accents.any((accent) => accent.$2 == selected);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 16),
      child: LayoutBuilder(builder: (context, constraints) {
        final width = (constraints.maxWidth / 6).clamp(48.0, 84.0);
        return Wrap(
          runSpacing: 14,
          alignment: WrapAlignment.center,
          children: [
            _Swatch(
              width: width,
              label: 'Clear',
              selected: selected == null,
              onTap: () => onSelected(null),
            ),
            for (final (label, color) in _accents)
              _Swatch(
                width: width,
                label: label,
                color: color,
                selected: selected == color,
                onTap: () => onSelected(color),
              ),
            _Swatch(
              width: width,
              label: 'Custom',
              rainbow: true,
              color: custom ? selected : null,
              selected: custom,
              onTap: onCustom,
            ),
          ],
        );
      }),
    );
  }
}

class _Swatch extends StatelessWidget {
  const _Swatch({
    required this.width,
    required this.label,
    required this.selected,
    required this.onTap,
    this.color,
    this.rainbow = false,
  });

  final double width;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final Color? color;
  final bool rainbow;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              Container(
                width: 44,
                height: 44,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: selected ? colors.onSurface : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                    border: color == null && !rainbow
                        ? Border.all(color: colors.onSurfaceVariant)
                        : null,
                    gradient: rainbow && color == null
                        ? SweepGradient(colors: [
                            for (final (_, accent) in _accents) accent,
                            _accents.first.$2,
                          ])
                        : null,
                  ),
                  child: const SizedBox.expand(),
                ),
              ),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: theme.textTheme.labelSmall
                    ?.copyWith(color: colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
