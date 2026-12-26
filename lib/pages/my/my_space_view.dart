import 'package:flutter/material.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/large_title_page.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/modules/my/watch_stats.dart';

enum MyDestination {
  theme,
  player,
  rules,
  history,
  downloads,
  sync,
  storage,
  about,
  all,
}

/// The Settings tab. [values] are the current choices shown in grey.
class MySpaceView extends StatelessWidget {
  const MySpaceView({
    super.key,
    required this.stats,
    required this.onOpen,
    this.values = const {},
  });

  final WatchStats stats;
  final ValueChanged<MyDestination> onOpen;
  final Map<MyDestination, String> values;

  @override
  Widget build(BuildContext context) {
    return LargeTitlePage(
      title: 'Settings',
      storageKey: 'my-space',
      trailing: GlassIconButton(
        icon: SF.sliders,
        symbol: 'slider.horizontal.3',
        label: 'All settings',
        onPressed: () => onOpen(MyDestination.all),
      ),
      slivers: [
        SliverSettingsBody(
          children: [
            ContentSection.group(
              title: 'Your activity',
              children: [
                _WatchStats(stats: stats),
                _entry('History', SF.history, MyDestination.history),
                _entry('Downloads', SF.downloads, MyDestination.downloads),
              ],
            ),
            ContentSection.group(
              title: 'Content and preferences',
              children: [
                _entry('Community sources', SF.puzzle, MyDestination.rules),
                _entry('Appearance', SF.palette, MyDestination.theme),
                _entry('Playback', SF.playCircle, MyDestination.player),
              ],
            ),
            ContentSection.group(
              title: 'Data and app',
              children: [
                _entry('Sync and backup', SF.cloud, MyDestination.sync),
                _entry('Storage', SF.storage, MyDestination.storage),
                _entry('About Starumi', SF.info, MyDestination.about),
                _entry('All settings', SF.gear, MyDestination.all),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _entry(String title, IconData icon, MyDestination destination) =>
      SettingsCategoryTile(
        icon: icon,
        title: title,
        value: values[destination],
        onTap: () => onOpen(destination),
      );
}

class _WatchStats extends StatelessWidget {
  const _WatchStats({required this.stats});

  final WatchStats stats;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            Expanded(
              child: _Count(
                  value: stats.watchedBangumiCount, label: 'Titles watched'),
            ),
            Expanded(
              child: _Count(
                  value: stats.watchedEpisodeCount, label: 'Episodes watched'),
            ),
          ],
        ),
      );
}

class _Count extends StatelessWidget {
  const _Count({required this.value, required this.label});

  final int value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '$value',
            style: theme.textTheme.headlineMedium
                ?.copyWith(fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          Text(
            label,
            style: theme.textTheme.bodySmall
                ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
