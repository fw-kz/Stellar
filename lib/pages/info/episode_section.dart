import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/services/show_details_service.dart';

/// How far through a show someone is.
class WatchedEpisodes {
  const WatchedEpisodes({this.watched = const {}, this.last});

  final Set<int> watched;

  /// The one watched most recently.
  final int? last;
}

/// "Episodes · 28", then each one with a round play button.
class SliverEpisodes extends StatelessWidget {
  const SliverEpisodes({
    super.key,
    required this.episodes,
    required this.watched,
    required this.newestFirst,
    required this.inset,
    required this.onPlay,
    required this.onSort,
    required this.onChangeSource,
  });

  /// Null while loading.
  final List<EpisodeInfo>? episodes;
  final WatchedEpisodes watched;
  final bool newestFirst;
  final double inset;
  final ValueChanged<int> onPlay;
  final VoidCallback onSort;
  final VoidCallback onChangeSource;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final episodes = this.episodes;
    return SliverPadding(
      padding: EdgeInsets.symmetric(horizontal: inset),
      sliver: SliverMainAxisGroup(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.only(top: 14, bottom: 4),
              child: Row(
                children: [
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text.rich(
                        TextSpan(
                          text: 'Episodes',
                          children: [
                            if (episodes != null && episodes.isNotEmpty)
                              TextSpan(
                                text: '  ·  ${episodes.length}',
                                style: TextStyle(
                                  color: colors.onSurfaceVariant,
                                  fontWeight: FontWeight.w400,
                                ),
                              ),
                          ],
                        ),
                        style: theme.textTheme.headlineSmall,
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Choose a source',
                    onPressed: onChangeSource,
                    icon: SFIcon(SF.swap, size: 21, color: colors.onSurface),
                  ),
                  IconButton(
                    tooltip: newestFirst ? 'Oldest first' : 'Newest first',
                    onPressed: onSort,
                    icon: SFIcon(SF.sortCircle, size: 24, color: colors.onSurface),
                  ),
                ],
              ),
            ),
          ),
          if (episodes == null)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.all(28),
                child: Center(
                  child: SizedBox.square(
                    dimension: 24,
                    child: CircularProgressIndicator(strokeWidth: 2.5),
                  ),
                ),
              ),
            )
          else if (episodes.isEmpty)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Text(
                  'No episodes are out yet',
                  style: theme.textTheme.bodyLarge
                      ?.copyWith(color: colors.onSurfaceVariant),
                ),
              ),
            )
          else
            SliverList.separated(
              itemCount: episodes.length,
              separatorBuilder: (_, _) => Divider(
                height: 0.5,
                thickness: 0.5,
                color: colors.outlineVariant,
              ),
              itemBuilder: (_, index) {
                final episode = episodes[
                    newestFirst ? episodes.length - 1 - index : index];
                return _EpisodeRow(
                  episode: episode,
                  watched: watched.watched.contains(episode.number),
                  last: watched.last == episode.number,
                  onPlay: () => onPlay(episode.number),
                );
              },
            ),
        ],
      ),
    );
  }
}

class _EpisodeRow extends StatelessWidget {
  const _EpisodeRow({
    required this.episode,
    required this.watched,
    required this.last,
    required this.onPlay,
  });

  final EpisodeInfo episode;
  final bool watched;
  final bool last;
  final VoidCallback onPlay;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final seen = watched && !last;
    final small =
        theme.textTheme.bodySmall?.copyWith(color: colors.onSurfaceVariant);
    final note = [
      if (episode.title != null) 'Episode ${episode.number}',
      if (last) 'Last watched' else if (seen) 'Watched',
    ].join('  ·  ');
    return Semantics(
      button: true,
      label: '${episode.label}. $note. Play',
      excludeSemantics: true,
      onTap: onPlay,
      child: InkWell(
        onTap: onPlay,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      episode.label,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: seen
                            ? colors.onSurfaceVariant
                            : colors.onSurface,
                      ),
                    ),
                    if (note.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(note, style: small),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 14),
              if (seen) ...[
                SFIcon(SF.check, size: 15, color: colors.onSurfaceVariant),
                const SizedBox(width: 10),
              ],
              SFIcon(
                SF.playCircleFill,
                size: 29,
                color: seen
                    ? colors.primary.withValues(alpha: 0.55)
                    : colors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
