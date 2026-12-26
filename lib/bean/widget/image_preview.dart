import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:photo_view/photo_view.dart';
import 'package:photo_view/photo_view_gallery.dart';

import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/media_error_widget.dart';
import 'package:kazumi/bean/widget/symbols.dart';

class ImageViewerRouteArgs {
  ImageViewerRouteArgs({
    required List<String> imageUrls,
    this.initialIndex = 0,
    this.heroTag,
  }) : imageUrls = List.unmodifiable(imageUrls);

  final List<String> imageUrls;
  final int initialIndex;
  final Object? heroTag;
}

class ImageViewer extends StatefulWidget {
  static const String routePath = '/image-preview';

  final List<String> imageUrls;
  final int initialIndex;
  final Object? heroTag;

  ImageViewer({
    super.key,
    required List<String> imageUrls,
    this.initialIndex = 0,
    this.heroTag,
  }) : imageUrls = List.unmodifiable(imageUrls);

  static Object heroTagFor(String imageUrl, int index) => '$imageUrl-$index';

  static Future<void> show(
    BuildContext context, {
    required List<String> imageUrls,
    int initialIndex = 0,
    Object? heroTag,
  }) async {
    if (imageUrls.isEmpty) return;

    final index = initialIndex.clamp(0, imageUrls.length - 1);
    final effectiveHeroTag = heroTag ??
        (imageUrls.length > 1
            ? ImageViewer.heroTagFor(imageUrls[index], index)
            : imageUrls[index]);
    await context.pushNamed(
      routePath,
      arguments: ImageViewerRouteArgs(
        imageUrls: imageUrls,
        initialIndex: index,
        heroTag: effectiveHeroTag,
      ),
    );
  }

  @override
  State<ImageViewer> createState() => _ImageViewerState();
}

class _ImageViewerState extends State<ImageViewer> {
  late final PhotoViewController _photoViewController;
  late final PhotoViewScaleStateController _scaleStateController;
  late final PageController _pageController;
  late int _currentIndex;
  final Map<int, PhotoViewController> _galleryControllers = {};
  final Map<int, PhotoViewScaleStateController> _galleryScaleStateControllers =
      {};
  bool get _isMultiImage => widget.imageUrls.length > 1;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _photoViewController = PhotoViewController();
    _scaleStateController = PhotoViewScaleStateController();
    _pageController = PageController(initialPage: widget.initialIndex);
  }

  @override
  void dispose() {
    _photoViewController.dispose();
    _scaleStateController.dispose();
    for (final controller in _galleryControllers.values) {
      controller.dispose();
    }
    for (final controller in _galleryScaleStateControllers.values) {
      controller.dispose();
    }
    _pageController.dispose();
    super.dispose();
  }

  void _closePreview() {
    context.pop();
  }

  Object _heroTagForIndex(int index) {
    if (index == widget.initialIndex && widget.heroTag != null) {
      return widget.heroTag!;
    }
    return ImageViewer.heroTagFor(widget.imageUrls[index], index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: Stack(
        children: [
          _isMultiImage ? _buildGallery() : _buildSingleImage(),
          Positioned(
            top: MediaQuery.of(context).padding.top + 16,
            right: 16,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.black.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: IconButton(
                onPressed: _closePreview,
                icon: const SFIcon(SF.close, color: Colors.white),
              ),
            ),
          ),
          if (_isMultiImage)
            Positioned(
              bottom: MediaQuery.of(context).padding.bottom + 24,
              left: 0,
              right: 0,
              child: Center(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text(
                    '${_currentIndex + 1} / ${widget.imageUrls.length}',
                    style: const TextStyle(color: Colors.white, fontSize: 14),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildErrorWidget() => const MediaErrorWidget(
        title: 'Couldn\'t load image',
        errMsg: 'Check your connection, then go back and open the image again.',
        icon: SF.photo,
      );

  Widget _buildSingleImage() {
    return GestureDetector(
      onTap: _closePreview,
      child: PhotoView(
        imageProvider: CachedNetworkImageProvider(widget.imageUrls.first),
        controller: _photoViewController,
        scaleStateController: _scaleStateController,
        minScale: PhotoViewComputedScale.contained,
        maxScale: PhotoViewComputedScale.covered * 3,
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        heroAttributes: widget.heroTag != null
            ? PhotoViewHeroAttributes(tag: widget.heroTag!)
            : null,
        loadingBuilder: (context, event) => const Center(
          child: LoadingIndicator(),
        ),
        errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
      ),
    );
  }

  Widget _buildGallery() {
    return GestureDetector(
      onTap: _closePreview,
      child: PhotoViewGallery.builder(
        pageController: _pageController,
        itemCount: widget.imageUrls.length,
        onPageChanged: (index) => setState(() => _currentIndex = index),
        backgroundDecoration: const BoxDecoration(color: Colors.black),
        loadingBuilder: (context, event) => const Center(
          child: LoadingIndicator(),
        ),
        builder: (context, index) {
          final imageUrl = widget.imageUrls[index];
          final controller = _galleryControllers.putIfAbsent(
            index,
            PhotoViewController.new,
          );
          final scaleStateController =
              _galleryScaleStateControllers.putIfAbsent(
            index,
            PhotoViewScaleStateController.new,
          );
          return PhotoViewGalleryPageOptions(
            imageProvider: CachedNetworkImageProvider(imageUrl),
            controller: controller,
            scaleStateController: scaleStateController,
            minScale: PhotoViewComputedScale.contained,
            maxScale: PhotoViewComputedScale.covered * 3,
            heroAttributes: index == _currentIndex
                ? PhotoViewHeroAttributes(tag: _heroTagForIndex(index))
                : null,
            errorBuilder: (context, error, stackTrace) => _buildErrorWidget(),
          );
        },
      ),
    );
  }
}
