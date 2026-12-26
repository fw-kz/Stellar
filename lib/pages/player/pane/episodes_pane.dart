import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/modules/download/download_module.dart';
import 'package:kazumi/modules/roads/road_module.dart';
import 'package:kazumi/bean/widget/pane.dart';
import 'package:kazumi/pages/video/episode_labels.dart';
import 'package:kazumi/pages/video/episode_range_strip.dart';
import 'package:kazumi/pages/video/video_controller.dart';
import 'package:kazumi/services/storage/storage.dart';
import 'package:kazumi/utils/episode_url.dart';

/// The show's episodes, opened at the one that plays.
class EpisodesPane extends StatefulWidget {
  const EpisodesPane({
    super.key,
    required this.title,
    required this.roads,
    required this.playing,
    required this.onSelected,
    required this.downloads,
    this.onDownload,
  });

  final String title;

  /// The servers, each with its own list.
  final List<Road> roads;
  final VideoEpisodeSelection playing;
  final void Function(int episode, int road) onSelected;

  /// Keyed by [episodeUrlKey].
  final Map<String, DownloadEpisode> downloads;

  /// Null when there is nothing to download.
  final ValueChanged<int>? onDownload;

  @override
  State<EpisodesPane> createState() => _EpisodesPaneState();
}

class _EpisodesPaneState extends State<EpisodesPane> {
  static const _tileGap = 8.0;
  static const _rangesHeight = 46.0;

  late int _server = math.max(
      0, math.min(widget.playing.road, widget.roads.length - 1));
  late int _range = _ranges.indexOf(_playsHere ? widget.playing.episode : 1);
  bool _grid = GStorage.getSetting(SettingsKeys.episodeGrid);
  ScrollController? _scroll;

  Road? get _road => widget.roads.isEmpty ? null : widget.roads[_server];
  int get _count => _road?.data.length ?? 0;
  EpisodeRanges get _ranges => EpisodeRanges(_count);
  EpisodeRange get _shown => _ranges.boundsOf(_range);
  bool get _playsHere => _server == widget.playing.road;

  double _scaled(double size) => MediaQuery.textScalerOf(context).scale(size);
  double get _rowHeight => math.max(PaneRow.minHeight, _scaled(22) + 12);
  double get _headingHeight => _scaled(22) + 8;

  /// Numbers fit in more columns than names.
  int get _columns {
    final road = _road;
    if (road == null) return 1;
    var longest = 0;
    for (var i = _shown.start; i <= _shown.end; i++) {
      longest = math.max(longest, _tileLabel(road, i).length);
    }
    final columns = longest <= 4
        ? 5
        : longest <= 10
            ? 3
            : 2;
    return math.max(1, (columns / (_scaled(15) / 15)).round());
  }

  static String _tileLabel(Road road, int episode) => episodeLabel(road, episode)
      .replaceFirst(RegExp(r'^Episode (?=\d+$)'), '');

  /// How far to scroll for the episode that plays, with the one before it in
  /// view as well. The top is best for as long as it shows both.
  double _offsetOfPlaying(double height) {
    final index = widget.playing.episode - _shown.start;
    if (!_playsHere || index <= 0 || widget.playing.episode > _shown.end) {
      return 0;
    }
    final above = (widget.roads.length > 1
            ? _rowHeight + PaneSection.margin.bottom
            : 0) +
        _headingHeight +
        (_ranges.hasRanges ? _rangesHeight : 0);
    final row = _grid ? index ~/ _columns : index;
    final extent = _grid ? _rowHeight + _tileGap : _rowHeight;
    if (above + (row + 1.5) * extent <= height) return 0;
    return above + math.max(0, row - 1.5) * extent;
  }

  @override
  void didUpdateWidget(EpisodesPane oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_server >= widget.roads.length) {
      _server = math.max(0, widget.roads.length - 1);
    }
    _range = _range.clamp(0, math.max(0, _ranges.rangeCount - 1));
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  void _selectServer(int server) {
    if (server == _server) return;
    setState(() {
      _server = server;
      _range = _ranges.indexOf(_playsHere ? widget.playing.episode : 1);
    });
    _revealPlaying();
  }

  /// Once the new list is there.
  void _revealPlaying() =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final scroll = _scroll;
        if (!mounted || scroll == null || !scroll.hasClients) return;
        final position = scroll.position;
        scroll.jumpTo(
          _offsetOfPlaying(position.viewportDimension)
              .clamp(0, position.maxScrollExtent),
        );
      });

  void _toggleGrid() {
    setState(() => _grid = !_grid);
    unawaited(GStorage.putSetting(SettingsKeys.episodeGrid, _grid));
    _revealPlaying();
  }

  @override
  Widget build(BuildContext context) {
    final onDownload = widget.onDownload;
    return PanePage.scrolling(
      title: widget.title.trim().isEmpty ? 'Episodes' : widget.title.trim(),
      actions: [
        if (_count > 0)
          PaneButton(
            icon: _grid ? SF.list : SF.grid,
            label: _grid ? 'Show as a list' : 'Show as a grid',
            onPressed: _toggleGrid,
          ),
        if (onDownload != null && _count > 0)
          PaneButton(
            icon: SF.download,
            label: 'Download episodes',
            onPressed: () => onDownload(_server),
          ),
      ],
      body: LayoutBuilder(
        builder: (context, constraints) => _list(constraints.maxHeight),
      ),
    );
  }

  Widget _list(double height) => CustomScrollView(
        shrinkWrap: true,
        controller: _scroll ??=
            ScrollController(initialScrollOffset: _offsetOfPlaying(height)),
        slivers: [
          if (widget.roads.length > 1) SliverToBoxAdapter(child: _servers()),
          SliverToBoxAdapter(
            child: SizedBox(
              height: _headingHeight,
              child: PaneHeading(
                _count == 1 ? '1 episode' : '$_count episodes',
              ),
            ),
          ),
          if (_ranges.hasRanges)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 0, 12, 10),
                child: EpisodeRangeStrip(
                  height: _rangesHeight - 10,
                  ranges: _ranges,
                  selectedIndex: _range,
                  activeRangeIndex: _playsHere
                      ? _ranges.indexOf(widget.playing.episode)
                      : null,
                  onSelected: (range) {
                    setState(() => _range = range);
                    _revealPlaying();
                  },
                ),
              ),
            ),
          if (_road case final road? when _count > 0)
            SliverPadding(
              padding: PaneSection.margin +
                  EdgeInsets.only(bottom: MediaQuery.paddingOf(context).bottom),
              sliver: _grid ? _tiles(road) : _rows(road),
            ),
        ],
      );

  Widget _servers() => PaneSection(
        children: [
          SizedBox(
            height: _rowHeight,
            child: PaneRow(
              icon: SF.server,
              title: 'Server',
              note: serverName(widget.roads, _server),
              leadsOn: true,
              onPressed: () => PaneNavigator.of(context).push(
                _ServersPage(
                  roads: widget.roads,
                  selected: _server,
                  onSelected: _selectServer,
                ),
              ),
            ),
          ),
        ],
      );

  DownloadEpisode? _downloadOf(Road road, int episode) =>
      widget.downloads[episodeUrlKey(road.data[episode - 1])];

  Widget _rows(Road road) {
    final count = _shown.end - _shown.start + 1;
    return DecoratedSliver(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(PaneSection.radius),
      ),
      sliver: SliverFixedExtentList.builder(
        itemExtent: _rowHeight,
        itemCount: count,
        itemBuilder: (context, index) {
          final episode = _shown.start + index;
          final playing = _playsHere && episode == widget.playing.episode;
          final download = _downloadOf(road, episode);
          Radius corner(bool rounded) =>
              Radius.circular(rounded ? PaneSection.radius : 0);
          return Material(
            type: MaterialType.transparency,
            borderRadius: BorderRadius.vertical(
              top: corner(index == 0),
              bottom: corner(index == count - 1),
            ),
            clipBehavior: Clip.antiAlias,
            child: Stack(
              children: [
                Positioned.fill(
                  child: PaneRow(
                    title: episodeLabel(road, episode),
                    note: playing
                        ? 'Playing'
                        : download?.status == DownloadStatus.downloading
                            ? '${downloadPercent(download)}%'
                            : null,
                    trailing: _mark(download, size: 18),
                    selected: playing,
                    onPressed: () => widget.onSelected(episode, _server),
                  ),
                ),
                if (index > 0)
                  const Positioned(
                    left: 0,
                    right: 0,
                    top: 0,
                    child: PaneDivider(),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _tiles(Road road) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return SliverGrid.builder(
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: _columns,
        mainAxisSpacing: _tileGap,
        crossAxisSpacing: _tileGap,
        mainAxisExtent: _rowHeight,
      ),
      itemCount: _shown.end - _shown.start + 1,
      itemBuilder: (context, index) {
        final episode = _shown.start + index;
        final playing = _playsHere && episode == widget.playing.episode;
        return Semantics(
          button: true,
          selected: playing,
          label: episodeLabel(road, episode),
          excludeSemantics: true,
          onTap: () => widget.onSelected(episode, _server),
          child: Material(
            color: playing ? colors.onSurface : colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(16),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: () => widget.onSelected(episode, _server),
              child: Stack(
                children: [
                  Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text(
                        _tileLabel(road, episode),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall?.copyWith(
                          color: playing ? colors.surface : colors.onSurface,
                          height: 1.15,
                        ),
                      ),
                    ),
                  ),
                  if (_mark(_downloadOf(road, episode), size: 11)
                      case final mark? when !playing)
                    Positioned(top: 5, right: 6, child: mark),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// Whether the episode is on this phone, or on its way.
  Widget? _mark(DownloadEpisode? download, {required double size}) {
    if (download == null) return null;
    final (icon, color) =
        downloadStatusIcon(download.status, Theme.of(context).colorScheme);
    return Semantics(
      label: downloadStatusLabel(download.status, download),
      child: SFIcon(icon, size: size, color: color),
    );
  }
}

class _ServersPage extends StatelessWidget {
  const _ServersPage({
    required this.roads,
    required this.selected,
    required this.onSelected,
  });

  final List<Road> roads;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) => PanePage(
        title: 'Server',
        children: [
          PaneSection(
            children: [
              for (final (i, road) in roads.indexed)
                PaneRow(
                  title: serverName(roads, i),
                  note: road.data.length == 1
                      ? '1 episode'
                      : '${road.data.length} episodes',
                  selected: i == selected,
                  onPressed: () {
                    PaneNavigator.of(context).back();
                    onSelected(i);
                  },
                ),
            ],
          ),
        ],
      );
}
