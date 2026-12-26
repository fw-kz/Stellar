import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/pages/player/controller/player_models.dart';
import 'package:kazumi/bean/widget/symbols.dart';

/// Watch Together messages, shown over the picture for a few seconds each.
class SyncPlayChatOverlay extends StatefulWidget {
  const SyncPlayChatOverlay({
    super.key,
    required this.messages,
    required this.controlsVisible,
    this.disableAnimations = false,
  });

  final Stream<SyncPlayChatMessage> messages;

  /// Lifts the messages clear of the bottom controls.
  final bool controlsVisible;
  final bool disableAnimations;

  static const Duration visibleFor = Duration(seconds: 7);
  static const int maxMessages = 4;

  @override
  State<SyncPlayChatOverlay> createState() => _SyncPlayChatOverlayState();
}

class _ChatEntry {
  _ChatEntry(this.message);

  final SyncPlayChatMessage message;
  late final Timer timer;
  bool leaving = false;
}

class _SyncPlayChatOverlayState extends State<SyncPlayChatOverlay> {
  final List<_ChatEntry> _entries = [];
  late final StreamSubscription<SyncPlayChatMessage> _subscription;

  @override
  void initState() {
    super.initState();
    _subscription = widget.messages.listen(_show);
  }

  @override
  void dispose() {
    _subscription.cancel();
    for (final entry in _entries) {
      entry.timer.cancel();
    }
    super.dispose();
  }

  void _show(SyncPlayChatMessage message) {
    final entry = _ChatEntry(message);
    entry.timer = Timer(SyncPlayChatOverlay.visibleFor, () {
      setState(() => entry.leaving = true);
      if (widget.disableAnimations) _remove(entry);
    });
    setState(() {
      _entries.add(entry);
      if (_entries.length > SyncPlayChatOverlay.maxMessages) {
        _entries.removeAt(0).timer.cancel();
      }
    });
  }

  void _remove(_ChatEntry entry) => setState(() => _entries.remove(entry));

  @override
  Widget build(BuildContext context) {
    if (_entries.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth <
              MediaQuery.textScalerOf(context).scale(600);
          return AnimatedPadding(
            duration: widget.disableAnimations
                ? Duration.zero
                : const Duration(milliseconds: 300),
            curve: Curves.easeInOut,
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              !widget.controlsVisible
                  ? 16
                  : compact
                      ? 56
                      : 120,
            ),
            child: Align(
              alignment: Alignment.bottomLeft,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: math.min(420, constraints.maxWidth * 0.7),
                ),
                // Short players keep the newest message in view.
                child: SingleChildScrollView(
                  reverse: true,
                  physics: const NeverScrollableScrollPhysics(),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [for (final entry in _entries) _bubble(entry)],
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _bubble(_ChatEntry entry) => TweenAnimationBuilder<double>(
        key: ObjectKey(entry),
        tween: Tween(begin: 0, end: entry.leaving ? 0 : 1),
        duration: widget.disableAnimations
            ? Duration.zero
            : const Duration(milliseconds: 220),
        onEnd: () {
          if (entry.leaving) _remove(entry);
        },
        builder: (context, shown, child) =>
            Opacity(opacity: shown, child: child),
        child: Padding(
          padding: const EdgeInsets.only(top: 6),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: const Color(0xA6000000),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              child: Semantics(
                liveRegion: true,
                child: Text.rich(
                  TextSpan(children: [
                    TextSpan(
                      text: entry.message.fromRemote
                          ? '${entry.message.username}  '
                          : 'You  ',
                      style: const TextStyle(
                        color: Colors.white70,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    TextSpan(text: entry.message.message),
                  ]),
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 14,
                    height: 1.3,
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

/// Writes to everyone in the Watch Together room.
class SyncPlayChatField extends StatefulWidget {
  const SyncPlayChatField({
    super.key,
    required this.onSend,
    this.onDone,
    this.onVideo = false,
  });

  /// Returns false when the message couldn't be sent.
  final Future<bool> Function(String message) onSend;

  /// Called when typing ends, so the player can take the keyboard back.
  final VoidCallback? onDone;

  /// White on the picture, instead of the sheet's own colours.
  final bool onVideo;

  /// The longest message a Syncplay server passes on.
  static const int maxLength = 150;

  @override
  State<SyncPlayChatField> createState() => _SyncPlayChatFieldState();
}

class _SyncPlayChatFieldState extends State<SyncPlayChatField> {
  final TextEditingController _text = TextEditingController();
  final FocusNode _focus = FocusNode();

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _finish() {
    if (!_focus.hasFocus) return;
    _focus.unfocus();
    widget.onDone?.call();
  }

  Future<void> _send() async {
    final message = _text.text.trim();
    _finish();
    if (message.isEmpty) return;
    _text.clear();
    if (await widget.onSend(message)) return;
    KazumiDialog.showToast(message: 'Couldn\'t send your message. Try again');
    // Give the words back unless a new message was started meanwhile.
    if (mounted && _text.text.isEmpty) _text.text = message;
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final ink = widget.onVideo ? Colors.white : colors.onSurface;
    final size = widget.onVideo ? 40.0 : 48.0;
    final outline = OutlineInputBorder(
      // Keeps the box visible on black bars.
      borderSide: widget.onVideo
          ? const BorderSide(color: Colors.white24)
          : BorderSide.none,
      borderRadius: BorderRadius.circular(size / 2),
    );
    return TextField(
      controller: _text,
      focusNode: _focus,
      maxLength: SyncPlayChatField.maxLength,
      textInputAction: TextInputAction.send,
      textCapitalization: TextCapitalization.sentences,
      textAlignVertical: TextAlignVertical.center,
      style: TextStyle(fontSize: 15, color: ink),
      cursorColor: widget.onVideo ? Colors.white : null,
      onSubmitted: (_) => unawaited(_send()),
      onTapOutside: (_) => _finish(),
      decoration: InputDecoration(
        isDense: true,
        filled: true,
        fillColor: widget.onVideo
            ? const Color(0x80000000)
            : colors.surfaceContainerHighest,
        hintText: 'Message the room',
        hintStyle: TextStyle(fontSize: 15, color: ink.withValues(alpha: 0.7)),
        counterText: '',
        constraints: BoxConstraints(minHeight: size, maxHeight: size),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16),
        border: outline,
        enabledBorder: outline,
        focusedBorder: outline,
        suffixIconConstraints: BoxConstraints.tightFor(
          width: size,
          height: size,
        ),
        suffixIcon: ValueListenableBuilder(
          valueListenable: _text,
          builder: (context, value, _) => IconButton(
            tooltip: 'Send message',
            padding: EdgeInsets.zero,
            color: ink,
            disabledColor: ink.withValues(alpha: 0.4),
            icon: const SFIcon(SF.arrowUp, size: 28),
            onPressed:
                value.text.trim().isEmpty ? null : () => unawaited(_send()),
          ),
        ),
      ),
    );
  }
}
