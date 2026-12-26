import 'dart:ui' as ui;

import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/dialog/dialog.dart';
import 'package:kazumi/bean/widget/glass_menu_button.dart';
import 'package:kazumi/modules/bangumi/bangumi_item.dart';
import 'package:kazumi/services/logging/logger.dart';
import 'package:saver_gallery/saver_gallery.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class InfoActionsMenu extends StatefulWidget {
  const InfoActionsMenu({super.key, required this.bangumiItem});

  final BangumiItem bangumiItem;

  @override
  State<InfoActionsMenu> createState() => _InfoActionsMenuState();
}

class _InfoActionsMenuState extends State<InfoActionsMenu> {
  bool _savingCover = false;

  String get _title => widget.bangumiItem.nameCn.trim().isEmpty
      ? widget.bangumiItem.name
      : widget.bangumiItem.nameCn;

  void _notify(String message) {
    if (mounted) KazumiDialog.showToast(context: context, message: message);
  }

  Future<void> _copyTitle() async {
    try {
      await Clipboard.setData(ClipboardData(text: _title));
      _notify('Title copied');
    } catch (error) {
      KazumiLogger().w('InfoActionsMenu: failed to copy title', error: error);
      _notify('Couldn\'t copy. Try again');
    }
  }

  Future<void> _openExternally() async {
    try {
      if (await launchUrl(
        Uri.https('anilist.co', '/anime/${widget.bangumiItem.id}'),
        mode: LaunchMode.externalApplication,
      )) {
        return;
      }
    } catch (error) {
      KazumiLogger().w('InfoActionsMenu: failed to open browser', error: error);
    }
    _notify('Couldn\'t open the browser');
  }

  Future<void> _saveCover() async {
    if (_savingCover) return;
    final item = widget.bangumiItem;
    final imageUrl = ['large', 'common', 'medium', 'small', 'grid']
        .map((size) => item.images[size]?.trim() ?? '')
        .firstWhere((url) => url.isNotEmpty, orElse: () => '');
    if (imageUrl.isEmpty) {
      _notify('No cover available');
      return;
    }
    final fileName = _coverFileName(_title, item.id);
    setState(() => _savingCover = true);
    try {
      final bytes = await _loadCoverPng(imageUrl);
      if (!mounted) return;

      final result = await SaverGallery.saveImage(
        bytes,
        fileName: fileName,
        skipIfExists: false,
      );
      if (!result.isSuccess) {
        throw StateError(result.errorMessage ?? 'Gallery save failed');
      }
      _notify('Saved to Photos');
    } catch (error) {
      KazumiLogger().w('InfoActionsMenu: failed to save cover', error: error);
      _notify('Couldn\'t save the cover. Try again');
    } finally {
      if (mounted) setState(() => _savingCover = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GlassMenuButton(
      icon: SF.more,
      symbol: 'ellipsis',
      label: 'More actions',
      entries: [
        GlassMenuEntry(
          onPressed: _savingCover ? null : _saveCover,
          symbol: 'photo',
          label: _savingCover ? 'Saving…' : 'Save cover',
        ),
        GlassMenuEntry(
          onPressed: _title.trim().isEmpty ? null : _copyTitle,
          symbol: 'doc.on.doc',
          label: 'Copy title',
        ),
        GlassMenuEntry(
          onPressed: _openExternally,
          symbol: 'safari',
          label: 'Open in browser',
        ),
      ],
    );
  }
}

String _coverFileName(String title, int subjectId) {
  final safeTitle = String.fromCharCodes(
    title
        .replaceAll(RegExp(r'[<>:"/\\|?*\x00-\x1f]'), '_')
        .trim()
        .runes
        .take(60),
  );
  return '${safeTitle.isEmpty ? 'cover' : safeTitle}-$subjectId.png';
}

Future<Uint8List> _loadCoverPng(String imageUrl) async {
  final file = await CachedNetworkImageProvider.defaultCacheManager
      .getSingleFile(imageUrl)
      .timeout(const Duration(seconds: 30));
  final codec = await ui.instantiateImageCodec(await file.readAsBytes());
  try {
    final frame = await codec.getNextFrame();
    try {
      // Normalize cached formats to PNG without downscaling.
      final data = await frame.image.toByteData(format: ui.ImageByteFormat.png);
      if (data == null) throw StateError('Could not encode cover');
      return data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      frame.image.dispose();
    }
  } finally {
    codec.dispose();
  }
}
