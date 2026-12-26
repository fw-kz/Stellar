import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:kazumi/utils/constants.dart';
import 'package:kazumi/utils/image_extension.dart';

typedef _DecodeSize = (int?, int?);

class NetworkImgLayer extends StatefulWidget {
  const NetworkImgLayer({
    super.key,
    this.src,
    required this.width,
    required this.height,
    this.fit = BoxFit.cover,
    this.type,
    this.fadeOutDuration,
    this.fadeInDuration,
    this.origAspectRatio,
    this.filterQuality = FilterQuality.high,
    this.color,
    this.colorBlendMode,
    this.borderRadius,
    this.preview,
    this.placeholder,
  });

  final String? src;
  final double width;
  final double height;
  final BoxFit fit;
  final String? type;
  final Duration? fadeOutDuration;
  final Duration? fadeInDuration;
  final double? origAspectRatio;
  final FilterQuality filterQuality;
  final Color? color;
  final BlendMode? colorBlendMode;
  final BorderRadius? borderRadius;

  /// The size this picture was already shown at. That copy is ready at once,
  /// so it stands in until the one for this size is too.
  final Size? preview;

  /// Shown until the picture is there, in place of the usual grey.
  final Widget? placeholder;

  @override
  State<NetworkImgLayer> createState() => _NetworkImgLayerState();
}

class _NetworkImgLayerState extends State<NetworkImgLayer> {
  Timer? _resizeTimer;
  _DecodeSize? _decodeSize;
  _DecodeSize? _targetDecodeSize;

  @override
  void didUpdateWidget(NetworkImgLayer oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.src != oldWidget.src ||
        widget.fit != oldWidget.fit ||
        widget.origAspectRatio != oldWidget.origAspectRatio) {
      _resizeTimer?.cancel();
      _decodeSize = null;
      _targetDecodeSize = null;
    }
  }

  _DecodeSize _resolveDecodeSize(_DecodeSize targetSize) {
    final currentSize = _decodeSize ??= targetSize;
    if (_targetDecodeSize == targetSize) return currentSize;

    _resizeTimer?.cancel();
    _targetDecodeSize = targetSize;
    if (currentSize != targetSize) {
      _resizeTimer = Timer(const Duration(milliseconds: 200), () {
        setState(() => _decodeSize = targetSize);
      });
    }
    return currentSize;
  }

  @override
  void dispose() {
    _resizeTimer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.src ?? '';
    if (imageUrl.isEmpty) {
      return _placeholder(context);
    }

    final decodeSize =
        _resolveDecodeSize(_cacheSize(context, widget.width, widget.height));
    return ClipRRect(
      clipBehavior: Clip.antiAlias,
      borderRadius: _borderRadius,
      child: _picture(
        decodeSize,
        placeholder: switch (widget.preview) {
          final shown? => _picture(
              _cacheSize(context, shown.width, shown.height),
              placeholder: _placeholder(context),
            ),
          null => _placeholder(context),
        },
      ),
    );
  }

  Widget _picture(_DecodeSize decodeSize, {required Widget placeholder}) {
    final fade =
        widget.preview == null ? const Duration(milliseconds: 120) : Duration.zero;
    return CachedNetworkImage(
      imageUrl: widget.src!,
      width: widget.width,
      height: widget.height,
      memCacheWidth: decodeSize.$1,
      memCacheHeight: decodeSize.$2,
      fit: widget.fit,
      fadeOutDuration: widget.fadeOutDuration ?? fade,
      fadeInDuration: widget.fadeInDuration ?? fade,
      filterQuality: widget.filterQuality,
      color: widget.color,
      colorBlendMode: widget.colorBlendMode,
      errorListener: (e) {
        KazumiLogger().w("NetworkImage: network image load error", error: e);
      },
      errorWidget: (_, _, _) => placeholder,
      placeholder: (_, _) => placeholder,
    );
  }

  _DecodeSize _cacheSize(BuildContext context, double width, double height) {
    final cacheWidth = width.cacheSize(context);
    final cacheHeight = height.cacheSize(context);
    final aspectRatio = width / height;
    final sourceAspectRatio = widget.origAspectRatio;

    switch (widget.fit) {
      case BoxFit.none:
      case BoxFit.scaleDown:
        // These modes depend on the original image dimensions.
        return (null, null);
      case BoxFit.fill:
        return (cacheWidth, cacheHeight);
      case BoxFit.fitWidth:
        return (cacheWidth, null);
      case BoxFit.fitHeight:
        return (null, cacheHeight);
      case BoxFit.contain:
        // A single decode axis preserves unknown source proportions.
        return sourceAspectRatio != null && sourceAspectRatio > aspectRatio
            ? (cacheWidth, null)
            : (null, cacheHeight);
      case BoxFit.cover:
        // Decode enough pixels along the axis that fills the box.
        if (sourceAspectRatio != null) {
          if (sourceAspectRatio < aspectRatio) return (cacheWidth, null);
          if (sourceAspectRatio > aspectRatio) return (null, cacheHeight);
        } else {
          if (aspectRatio > 1) return (null, cacheHeight);
          if (aspectRatio < 1) return (cacheWidth, null);
        }
        return (cacheWidth, cacheHeight);
    }
  }

  BorderRadius get _borderRadius =>
      widget.borderRadius ??
      BorderRadius.circular(switch (widget.type) {
        'avatar' => 50,
        'emote' => 0,
        _ => StyleString.imgRadius.x,
      });

  Widget _placeholder(BuildContext context) {
    if (widget.placeholder case final placeholder?) return placeholder;
    final width = widget.width;
    final height = widget.height;
    final type = widget.type;
    return Container(
      width: width,
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: Theme.of(context)
            .colorScheme
            .onInverseSurface
            .withValues(alpha: 0.4),
        borderRadius: _borderRadius,
      ),
      child: type == 'bg'
          ? const SizedBox()
          : Center(
              child: Image.asset(
                type == 'avatar'
                    ? 'assets/images/noface.jpeg'
                    : 'assets/images/loading.png',
                width: width,
                height: height,
                cacheWidth: width.cacheSize(context),
                cacheHeight: height.cacheSize(context),
              ),
            ),
    );
  }
}
