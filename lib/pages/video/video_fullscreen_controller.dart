import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:mobx/mobx.dart';

/// Explicit fullscreen owns a local history entry; rotation does not.
class VideoFullscreenController {
  VideoFullscreenController({
    required Future<void> Function(bool fullscreen) applyFullscreen,
  }) : _applyFullscreen = applyFullscreen;

  final Future<void> Function(bool fullscreen) _applyFullscreen;
  final Observable<LocalHistoryEntry?> _entry = Observable(null);
  ModalRoute<dynamic>? _route;
  Future<void> _lastRequest = Future.value();
  Future<void>? _closeFuture;

  bool get isFullscreen => _entry.value != null;

  void attach(ModalRoute<dynamic> route) {
    assert(_route == null || identical(_route, route));
    _route = route;
  }

  Future<void> toggle() => setFullscreen(!isFullscreen);

  Future<void> setFullscreen(bool fullscreen) {
    if (_closeFuture != null || fullscreen == isFullscreen) return _lastRequest;
    final route = _route;
    if (route == null) {
      throw StateError('Attach the video route before entering fullscreen.');
    }
    if (fullscreen) {
      late final LocalHistoryEntry entry;
      entry = LocalHistoryEntry(
        impliesAppBarDismissal: false,
        onRemove: () {
          if (!identical(_entry.value, entry)) return;
                _setEntry(null);
          unawaited(_requestFullscreen(false));
        },
      );
      route.addLocalHistoryEntry(entry);
      _setEntry(entry);
    } else {
      _removeEntry();
    }
    return _requestFullscreen(fullscreen);
  }

  void _setEntry(LocalHistoryEntry? entry) {
    runInAction(() => _entry.value = entry);
  }

  void _removeEntry() {
    final entry = _entry.value;
    _setEntry(null);
    entry?.remove();
  }

  Future<void> _requestFullscreen(bool fullscreen) {
    return _lastRequest = _applyFullscreen(fullscreen);
  }

  Future<void> close() {
    if (_closeFuture != null) return _closeFuture!;
    _removeEntry();
    _route = null;
    return _closeFuture = _requestFullscreen(false);
  }
}
