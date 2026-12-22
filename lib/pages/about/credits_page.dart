import 'package:flutter/material.dart';

import 'package:kazumi/bean/settings/settings_detail_scaffold.dart';
import 'package:kazumi/bean/widget/content_section.dart';
import 'package:kazumi/pages/about/about_widgets.dart';
import 'package:kazumi/request/config/api_endpoints.dart';

class CreditsPage extends StatelessWidget {
  const CreditsPage({super.key});

  @override
  Widget build(BuildContext context) => SettingsDetailScaffold(
        title: const Text('Credits'),
        body: AboutContent(
          children: [
            ContentSection.group(
              title: 'Contributions',
              children: const [
                AboutLinkTile(
                  icon: Icons.people_outline_rounded,
                  title: 'Contributors',
                  url: '${ApiEndpoints.sourceUrl}/graphs/contributors',
                ),
                AboutLinkTile(
                  icon: Icons.code_rounded,
                  title: 'Kazumi',
                  subtitle: 'The app this is built on',
                  url: ApiEndpoints.sourceUrl,
                ),
                AboutLinkTile(
                  icon: Icons.palette_outlined,
                  title: 'Vesper',
                  subtitle: 'Design inspiration',
                  url: 'https://github.com/DjangoCustard225/Vesper',
                ),
              ],
            ),
            const SizedBox(height: 24),
            ContentSection.group(
              title: 'Services',
              children: const [
                AboutLinkTile(
                  icon: Icons.menu_book_rounded,
                  title: 'AniList',
                  subtitle: 'Show info',
                  url: 'https://anilist.co',
                ),
                AboutLinkTile(
                  icon: Icons.title_rounded,
                  title: 'ani.zip, TheTVDB and Metahub',
                  subtitle: 'Title artwork',
                  url: 'https://www.thetvdb.com',
                ),
                AboutLinkTile(
                  icon: Icons.subtitles_rounded,
                  title: 'DanDanPlay',
                  subtitle: 'Live comments',
                  url: ApiEndpoints.dandanIndex,
                ),
                AboutLinkTile(
                  icon: Icons.image_search_rounded,
                  title: 'trace.moe',
                  subtitle: 'Image search',
                  url: 'https://trace.moe',
                ),
              ],
            ),
            const SizedBox(height: 24),
            ContentSection.group(
              title: 'Open-source projects',
              children: const [
                AboutLinkTile(
                  icon: Icons.flutter_dash_rounded,
                  title: 'Flutter',
                  subtitle: 'App framework',
                  url: 'https://flutter.dev',
                ),
                AboutLinkTile(
                  icon: Icons.play_circle_outline_rounded,
                  title: 'media-kit',
                  subtitle: 'Video playback',
                  url: 'https://github.com/media-kit/media-kit',
                ),
                AboutLinkTile(
                  icon: Icons.auto_awesome_rounded,
                  title: 'Anime4K',
                  subtitle: 'Live upscaling',
                  url: 'https://github.com/bloc97/Anime4K',
                ),
                AboutLinkTile(
                  icon: Icons.sync_rounded,
                  title: 'Syncplay',
                  subtitle: 'Synced playback',
                  url: 'https://github.com/Syncplay/syncplay',
                ),
                AboutLinkTile(
                  icon: Icons.account_tree_rounded,
                  title: 'XpathSelector',
                  subtitle: 'XPath parsing',
                  url: 'https://github.com/simonkimi/xpath_selector',
                ),
                AboutLinkTile(
                  icon: Icons.video_settings_rounded,
                  title: 'avbuild',
                  subtitle: 'Non-standard stream support',
                  url: 'https://github.com/wang-bin/avbuild',
                ),
                AboutLinkTile(
                  icon: Icons.storage_rounded,
                  title: 'Hive CE',
                  subtitle: 'Local storage',
                  url: 'https://github.com/IO-Design-Team/hive_ce',
                ),
              ],
            ),
          ],
        ),
      );
}
