import 'package:flutter/material.dart';

import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/modules/bangumi/sync_priority.dart';
import 'package:kazumi/modules/collect/collect_sync_plan.dart';

enum CollectSyncDestination { webDavSettings, bangumiSettings }

enum CollectSyncStep {
  webDav('WebDAV library', 'Merge this device and the cloud', Icons.cloud_sync_rounded),
  bangumi('Bangumi status', 'Sync watch status', Icons.bookmarks_rounded),
  upload('Upload to WebDAV', 'Upload the merged library', Icons.cloud_upload_rounded);

  const CollectSyncStep(this._title, this._description, this._icon);

  final String _title;
  final String _description;
  final IconData _icon;

  CollectSyncDestination get _settings => switch (this) {
        bangumi => CollectSyncDestination.bangumiSettings,
        webDav || upload => CollectSyncDestination.webDavSettings,
      };
}

typedef CollectSyncOperation = Future<bool> Function(
  CollectSyncStep step, {
  required ValueChanged<String> onError,
  required void Function(String message, int current, int total) onProgress,
});

enum _StepStatus { waiting, running, succeeded, failed, skipped }

enum _SyncPhase { ready, running, finished }

class _StepState {
  _StepState(this.step);

  final CollectSyncStep step;
  _StepStatus status = _StepStatus.waiting;
  String? message;
  double? progress;
}

class CollectSyncDialog extends StatefulWidget {
  const CollectSyncDialog({
    super.key,
    required this.plan,
    required this.priority,
    required this.onSync,
  });

  final CollectSyncPlan plan;
  final BangumiSyncPriority priority;
  final CollectSyncOperation onSync;

  @override
  State<CollectSyncDialog> createState() => _CollectSyncDialogState();
}

class _CollectSyncDialogState extends State<CollectSyncDialog> {
  late List<_StepState> _steps = _createSteps();
  _SyncPhase _phase = _SyncPhase.ready;

  bool get _running => _phase == _SyncPhase.running;
  bool get _finished => _phase == _SyncPhase.finished;

  List<_StepState> _createSteps() => [
        if (widget.plan.shouldSyncWebDavCollectibles)
          _StepState(CollectSyncStep.webDav),
        if (widget.plan.shouldSyncBangumi) _StepState(CollectSyncStep.bangumi),
        if (widget.plan.shouldSyncWebDavCollectibles &&
            widget.plan.shouldSyncBangumi)
          _StepState(CollectSyncStep.upload),
      ];

  // Removed routes can stay mounted until their exit animation ends.
  bool get _active => mounted && (ModalRoute.of(context)?.isActive ?? false);
  bool get _hasFailure =>
      _steps.any((step) => step.status == _StepStatus.failed);
  bool get _hasSuccess =>
      _steps.any((step) => step.status == _StepStatus.succeeded);

  Future<void> _start() async {
    if (_running || !widget.plan.canSync) return;
    setState(() {
      _steps = _createSteps();
      _phase = _SyncPhase.running;
    });
    for (final state in _steps) {
      if (!_active) return;
      if (state.step == CollectSyncStep.upload &&
          !widget.plan.shouldUploadWebDavAfterBangumi(
            webDavSynced: _steps.any((s) =>
                s.step == CollectSyncStep.webDav &&
                s.status == _StepStatus.succeeded),
            bangumiSynced: _steps.any((s) =>
                s.step == CollectSyncStep.bangumi &&
                s.status == _StepStatus.succeeded),
          )) {
        setState(() {
          state.status = _StepStatus.skipped;
          state.message = 'The first two steps didn\'t finish';
        });
        continue;
      }
      setState(() {
        state.status = _StepStatus.running;
        state.message = 'Connecting…';
      });
      bool succeeded = false;
      String? failure;
      try {
        succeeded = await widget.onSync(
          state.step,
          onError: (message) => failure = message,
          onProgress: (message, current, total) {
            if (!_active || state.status != _StepStatus.running) return;
            setState(() {
              state.message =
                  total > 0 ? '$message · $current / $total' : message;
              state.progress = total > 0
                  ? (current / total).clamp(0.0, 1.0).toDouble()
                  : null;
            });
          },
        );
      } catch (_) {
        failure ??= 'Connection lost. Check your network or settings';
      }
      if (!_active) return;
      setState(() {
        state.status = succeeded ? _StepStatus.succeeded : _StepStatus.failed;
        state.message = succeeded ? null : failure ?? 'Check your network or sync settings';
        state.progress = null;
      });
    }
    if (!_active) return;
    setState(() => _phase = _SyncPhase.finished);
  }

  String get _title {
    if (!widget.plan.canSync) return 'Turn on library sync';
    if (_running) return 'Syncing library';
    if (!_finished) return 'Sync library';
    if (!_hasFailure) return 'Library synced';
    return _hasSuccess ? 'Partly synced' : 'Sync didn\'t finish';
  }

  String? get _description {
    if (!widget.plan.canSync) return null;
    if (_running) {
      final current = _steps.indexWhere((s) => s.status == _StepStatus.running);
      return 'Step ${current + 1} of ${_steps.length} · Keep the app open';
    }
    if (!_finished) return 'Sync every library category';
    if (_hasFailure && _hasSuccess) return 'Changes made so far were kept';
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 200);
    final failed = _finished && _hasFailure;
    final description = _description;
    return PopScope(
      canPop: !_running,
      child: AlertDialog(
        constraints: const BoxConstraints(minWidth: 280, maxWidth: 440),
        insetPadding: const EdgeInsets.all(24),
        backgroundColor: colors.surfaceContainerHigh,
        surfaceTintColor: Colors.transparent,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(28)),
        clipBehavior: Clip.antiAlias,
        scrollable: true,
        iconPadding: const EdgeInsets.fromLTRB(24, 24, 24, 0),
        icon: Center(
          child: AnimatedSwitcher(
            duration: duration,
            child: _running
                ? LoadingIndicator(
                    key: const ValueKey('syncing'),
                    size: 64,
                    color: colors.primary,
                    semanticsLabel: 'Syncing library',
                  )
                : StateIconBadge(
                    key: ValueKey((_finished, failed)),
                    icon: failed
                        ? Icons.sync_problem_rounded
                        : _finished
                            ? Icons.done_all_rounded
                            : Icons.sync_rounded,
                    size: 64,
                    iconSize: 32,
                    backgroundColor: failed
                        ? colors.errorContainer
                        : colors.primaryContainer,
                    foregroundColor: failed
                        ? colors.onErrorContainer
                        : colors.onPrimaryContainer,
                  ),
          ),
        ),
        titlePadding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
        title: Semantics(
          liveRegion: true,
          child: Text(_title, textAlign: TextAlign.center),
        ),
        titleTextStyle: theme.textTheme.headlineSmall?.copyWith(
          color: colors.onSurface,
          fontWeight: FontWeight.w600,
        ),
        contentPadding:
            EdgeInsets.fromLTRB(24, description == null ? 20 : 12, 24, 24),
        content: SizedBox(
          width: 392,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (description != null) ...[
                Text(description,
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium
                        ?.copyWith(color: colors.onSurfaceVariant)),
                const SizedBox(height: 24),
              ],
              if (!widget.plan.canSync) ...[
                _setupRow(CollectSyncDestination.webDavSettings),
                const SizedBox(height: splitListRowGap),
                _setupRow(CollectSyncDestination.bangumiSettings),
              ] else ...[
                for (var i = 0; i < _steps.length; i++) ...[
                  if (i > 0) const SizedBox(height: splitListRowGap),
                  _stepRow(_steps[i], i),
                ],
                if (_phase == _SyncPhase.ready &&
                    widget.plan.shouldSyncBangumi) ...[
                  const SizedBox(height: 16),
                  Text(
                    'If there\'s a conflict: ${widget.priority.label}',
                    style: theme.textTheme.bodySmall
                        ?.copyWith(color: colors.onSurfaceVariant),
                  ),
                ],
              ],
            ],
          ),
        ),
        actionsPadding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        actionsOverflowButtonSpacing: 8,
        actions: _running
            ? null
            : [
                if (!_finished || failed)
                  TextButton(
                    style: TextButton.styleFrom(
                      minimumSize: const Size(64, 48),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    child:
                        Text(widget.plan.canSync && !_finished ? 'Cancel' : 'Close'),
                  ),
                if (widget.plan.canSync)
                  StateActionButton(
                    onPressed: _finished && !failed
                        ? () => Navigator.of(context).pop()
                        : _start,
                    icon: _finished
                        ? (failed ? Icons.refresh_rounded : Icons.check_rounded)
                        : Icons.sync_rounded,
                    text: _finished ? (failed ? 'Sync again' : 'Done') : 'Start sync',
                  ),
              ],
      ),
    );
  }

  Widget _setupRow(CollectSyncDestination destination) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final (title, description, icon) = switch (destination) {
      CollectSyncDestination.webDavSettings => (
          'WebDAV',
          'Set up a server to sync your library',
          Icons.cloud_sync_rounded
        ),
      CollectSyncDestination.bangumiSettings => (
          'Bangumi',
          'Connect an account to sync status',
          Icons.bookmarks_rounded
        ),
    };
    return SplitListRow(
      first: destination.index == 0,
      last: destination.index == CollectSyncDestination.values.length - 1,
      onTap: () => Navigator.of(context).pop(destination),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        leading: Icon(icon, color: colors.primary),
        title: Text(title, style: theme.textTheme.titleSmall),
        subtitle: Text(description),
        trailing: const Icon(Icons.chevron_right_rounded),
      ),
    );
  }

  Widget _stepRow(_StepState state, int index) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final active = state.status == _StepStatus.running;
    final failed = state.status == _StepStatus.failed;
    final detail = state.status == _StepStatus.waiting
        ? (_running ? null : state.step._description)
        : state.message;
    final foreground = failed
        ? colors.onErrorContainer
        : active
            ? colors.onSecondaryContainer
            : colors.onSurface;
    final statusLabel = switch (state.status) {
      _StepStatus.waiting => _running ? 'Waiting' : 'Step ${index + 1}',
      _StepStatus.running => 'Syncing',
      _StepStatus.succeeded => 'Done',
      _StepStatus.failed => 'Not finished',
      _StepStatus.skipped => 'Skipped',
    };
    final icon = switch (state.status) {
      _StepStatus.succeeded => Icons.check_circle_rounded,
      _StepStatus.failed => Icons.error_outline_rounded,
      _StepStatus.skipped => Icons.remove_circle_outline_rounded,
      _ => state.step._icon,
    };
    return Semantics(
      container: true,
      child: Material(
        color: failed
            ? colors.errorContainer
            : active
                ? colors.secondaryContainer
                : colors.surfaceContainerLow,
        borderRadius: splitListRowRadius(
          first: index == 0,
          last: index == _steps.length - 1,
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(icon, size: 24, color: foreground),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(state.step._title,
                            style: theme.textTheme.titleSmall
                                ?.copyWith(color: foreground)),
                        Text(statusLabel,
                            style: theme.textTheme.labelMedium?.copyWith(
                                color: active || failed
                                    ? foreground
                                    : colors.onSurfaceVariant)),
                      ],
                    ),
                    if (detail != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        detail,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: active || failed
                              ? foreground
                              : colors.onSurfaceVariant,
                        ),
                      ),
                    ],
                    if (failed && _finished) ...[
                      const SizedBox(height: 4),
                      TextButton.icon(
                        style: TextButton.styleFrom(
                          foregroundColor: colors.onErrorContainer,
                          minimumSize: const Size(48, 48),
                        ),
                        onPressed: () =>
                            Navigator.of(context).pop(state.step._settings),
                        icon: const Icon(Icons.settings_rounded, size: 18),
                        label: const Text('Check settings'),
                      ),
                    ],
                    if (active && state.progress != null) ...[
                      const SizedBox(height: 12),
                      LinearProgressIndicator(
                        value: state.progress,
                        color: colors.primary,
                        backgroundColor:
                            colors.onSecondaryContainer.withValues(alpha: 0.12),
                        minHeight: 4,
                        borderRadius: BorderRadius.circular(4),
                        trackGap: 4,
                        semanticsLabel: state.step._title,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
