import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/card/network_img_layer.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/settings/settings_list.dart';
import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/bean/widget/empty_state_widget.dart';
import 'package:kazumi/bean/widget/error_widget.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/large_title_page.dart';
import 'package:kazumi/bean/widget/page_motion.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/pages/popular/episode_news.dart';

/// New and coming episodes of the shows in the library.
class NewsPage extends StatefulWidget {
  const NewsPage({super.key, required this.news});

  final EpisodeNews news;

  @override
  State<NewsPage> createState() => _NewsPageState();
}

class _NewsPageState extends State<NewsPage> {
  EpisodeNews get _news => widget.news;

  @override
  void initState() {
    super.initState();
    _open();
  }

  Future<void> _open() async {
    await _news.refresh();
    await _news.markSeen();
  }

  Future<void> _setAlerts(bool? on) async {
    final allowed = await _news.setAlerts(on ?? false);
    if (!allowed) {
      KazumiDialog.showToast(
          message:
              'Alerts are off for Starumi. Turn them on in the iPhone\'s Settings');
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: _news,
        builder: (context, _) {
          final aired = _news.aired;
          final upcoming = _news.upcoming;
          return LargeTitlePage(
            title: 'Episodes',
            leading: GlassIconButton.back(() => context.maybePop()),
            slivers: [
              SliverSettingsBody(
                children: [
                  ContentSection.group(
                    title: 'Alerts',
                    children: [
                      SettingsTile.switchTile(
                        leading: SF.bell,
                        title: const Text('Alert me on this iPhone'),
                        initialValue: _news.alerts,
                        onToggle: _setAlerts,
                      ),
                    ],
                  ),
                  if (aired.isNotEmpty)
                    ContentSection.group(
                      title: 'New episodes',
                      children: [for (final item in aired) _Episode(item)],
                    ),
                  if (upcoming.isNotEmpty)
                    ContentSection.group(
                      title: 'Coming up',
                      children: [for (final item in upcoming) _Episode(item)],
                    ),
                  if (_news.loading)
                    const Padding(
                      padding: EdgeInsets.all(24),
                      child: Center(child: CircularProgressIndicator()),
                    )
                  else if (_news.failed)
                    GeneralErrorWidget(
                      title: 'Couldn\'t load episodes',
                      errMsg: 'Check your internet connection and try again.',
                      onRetry: () => _news.refresh(force: true),
                    )
                  else if (aired.isEmpty && upcoming.isEmpty)
                    const GeneralEmptyState(
                      icon: SF.bell,
                      title: 'Shows in your library that are still airing '
                          'appear here',
                    ),
                ],
              ),
            ],
          );
        },
      );
}

class _Episode extends StatelessWidget {
  const _Episode(this.item);

  final EpisodeNewsItem item;

  static const _days = [
    'Monday', 'Tuesday', 'Wednesday', 'Thursday', //
    'Friday', 'Saturday', 'Sunday',
  ];

  /// "Today 17:30", "Friday 17:30" or "12/11".
  static String _when(DateTime time, DateTime now) {
    final days = DateTime(time.year, time.month, time.day)
        .difference(DateTime(now.year, now.month, now.day))
        .inHours;
    final clock = '${'${time.hour}'.padLeft(2, '0')}:'
        '${'${time.minute}'.padLeft(2, '0')}';
    return switch ((days / 24).round()) {
      0 => 'Today $clock',
      -1 => 'Yesterday',
      1 => 'Tomorrow $clock',
      > -7 && < 7 => '${_days[time.weekday - 1]} $clock',
      _ => '${time.day}/${time.month}',
    };
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondary = theme.textTheme.bodySmall
        ?.copyWith(color: theme.colorScheme.onSurfaceVariant);
    return InkWell(
      onTap: () => ZoomCard.open(context,
          () => context.pushNamed('/info/', arguments: item.show)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            SizedBox(
              width: 44,
              height: 62,
              child: ZoomCard(
                radius: 8,
                child: NetworkImgLayer(
                  src: item.show.images['large'],
                  width: 44,
                  height: 62,
                  borderRadius: BorderRadius.zero,
                ),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(item.show.nameCn,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodyLarge),
                  Text('Episode ${item.airing.episode}', style: secondary),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(_when(item.airing.time.toLocal(), DateTime.now()),
                style: secondary),
          ],
        ),
      ),
    );
  }
}
