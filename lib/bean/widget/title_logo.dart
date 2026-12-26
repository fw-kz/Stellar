import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/services/title_logo_service.dart';

/// A show's own title artwork, or its name in heavy type when there is none.
class TitleLogo extends StatefulWidget {
  const TitleLogo({super.key, required this.item, this.compact = false});

  final BangumiItem item;

  /// Smaller and left aligned, for cards.
  final bool compact;

  @override
  State<TitleLogo> createState() => _TitleLogoState();
}

class _TitleLogoState extends State<TitleLogo> {
  TitleLogoArt? _art;
  bool _waiting = true;
  bool _failed = false;

  String get _name =>
      widget.item.nameCn.isEmpty ? widget.item.name : widget.item.nameCn;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(TitleLogo oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.id != widget.item.id) _load();
  }

  Future<void> _load() async {
    final id = widget.item.id;
    final known = TitleLogoService.instance.remembered(id);
    _art = known?.art;
    _failed = false;
    _waiting = known == null;
    if (!_waiting) return;
    // The name takes over if the artwork is slow; it still swaps in later.
    Future.delayed(const Duration(seconds: 3), () {
      if (mounted && _waiting && widget.item.id == id) {
        setState(() => _waiting = false);
      }
    });
    final art = await TitleLogoService.instance.find(widget.item);
    if (!mounted || widget.item.id != id) return;
    setState(() {
      _art = art;
      _waiting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final compact = widget.compact;
    final box = compact ? const Size(190, 58) : const Size(320, 120);
    final alignment = compact ? Alignment.bottomLeft : Alignment.bottomCenter;
    final art = _failed ? null : _art;

    final Widget child;
    if (art != null) {
      child = SizedBox.fromSize(
        key: ValueKey(art.url),
        size: box,
        child: _Artwork(
          url: art.url,
          alignment: alignment,
          onError: () {
            if (mounted) setState(() => _failed = true);
          },
        ),
      );
    } else if (_waiting) {
      child = SizedBox.fromSize(key: const ValueKey('waiting'), size: box);
    } else {
      child = _TitleText(
        key: const ValueKey('name'),
        title: _name,
        compact: compact,
      );
    }
    return Semantics(
      header: true,
      label: _name,
      excludeSemantics: true,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 250),
        layoutBuilder: (current, previous) =>
            Stack(alignment: alignment, children: [...previous, ?current]),
        child: child,
      ),
    );
  }
}

/// The logo over a soft shadow in its own shape, so it stands out from art.
class _Artwork extends StatelessWidget {
  const _Artwork({
    required this.url,
    required this.alignment,
    required this.onError,
  });

  final String url;
  final Alignment alignment;
  final VoidCallback onError;

  Widget _image({Color? color}) => Image(
    image: CachedNetworkImageProvider(url),
    fit: BoxFit.contain,
    alignment: alignment,
    color: color,
    colorBlendMode: color == null ? null : BlendMode.srcIn,
    filterQuality: FilterQuality.medium,
    gaplessPlayback: true,
    errorBuilder: (_, _, _) {
      if (color == null) {
        WidgetsBinding.instance.addPostFrameCallback((_) => onError());
      }
      return const SizedBox.shrink();
    },
  );

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    clipBehavior: Clip.none,
    children: [
      Transform.translate(
        offset: const Offset(0, 4),
        child: ImageFiltered(
          imageFilter: ui.ImageFilter.blur(sigmaX: 9, sigmaY: 9),
          child: _image(color: const Color(0xA6000000)),
        ),
      ),
      _image(),
    ],
  );
}

class _TitleText extends StatelessWidget {
  const _TitleText({super.key, required this.title, required this.compact});

  final String title;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    if (compact) {
      return Text(
        title,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: text.titleMedium?.copyWith(
          color: Colors.white,
          fontWeight: FontWeight.w700,
        ),
      );
    }
    // "Frieren: Beyond Journey's End" reads as a name with a line under it.
    final cut = title.indexOf(': ');
    final name = cut > 1 ? title.substring(0, cut) : title;
    final rest = cut > 1 ? title.substring(cut + 2) : '';
    const shadows = [
      Shadow(color: Color(0x99000000), blurRadius: 14, offset: Offset(0, 4)),
    ];
    final size = switch (name.length) {
      <= 12 => 50.0,
      <= 20 => 42.0,
      <= 34 => 34.0,
      _ => 28.0,
    };
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 360),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          ShaderMask(
            blendMode: BlendMode.modulate,
            shaderCallback: (bounds) => const LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Colors.white, Color(0xFFC9CCD6)],
              stops: [0, 0.45, 1],
            ).createShader(bounds),
            child: Text(
              name,
              textAlign: TextAlign.center,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: text.displaySmall?.copyWith(
                color: Colors.white,
                fontSize: size,
                height: 1,
                fontWeight: FontWeight.w900,
                letterSpacing: -size * 0.035,
                shadows: shadows,
              ),
            ),
          ),
          if (rest.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              rest.toUpperCase(),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              textScaler: TextScaler.noScaling,
              style: text.labelMedium?.copyWith(
                color: const Color(0xE6FFFFFF),
                fontWeight: FontWeight.w700,
                letterSpacing: 2.2,
                shadows: shadows,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
