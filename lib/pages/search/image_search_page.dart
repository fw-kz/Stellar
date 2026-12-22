import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_mobx/flutter_mobx.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:url_launcher/url_launcher.dart';

import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/bean/dialog/dialog_helper.dart';
import 'package:kazumi/bean/widget/connected_button_group.dart';
import 'package:kazumi/bean/widget/empty_state_widget.dart';
import 'package:kazumi/bean/widget/error_widget.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/split_list_row.dart';
import 'package:kazumi/bean/widget/state_presentation.dart';
import 'package:kazumi/modules/search/image_search_module.dart';
import 'package:kazumi/pages/search/search_controller.dart';

part 'image_search_widgets.dart';

class ImageSearchPage extends StatefulWidget {
  const ImageSearchPage({super.key, required this.controller});

  final SearchPageController controller;

  @override
  State<ImageSearchPage> createState() => _ImageSearchPageState();
}

class _ImageSearchPageState extends State<ImageSearchPage> {
  final _urlController = TextEditingController();
  final _urlFocus = FocusNode();
  final _pageScroll = ScrollController();
  final _sourceScroll = ScrollController();
  final _resultScroll = ScrollController();
  final _resultsKey = GlobalKey();
  final _picker = ImagePicker();
  Timer? _previewDebounce;
  File? _imageFile;
  String _previewUrl = '';
  String _lastUrlText = '';
  String? _inputError;
  bool _useUrl = false;
  bool _isPicking = false;
  bool _userScrolledDuringSearch = false;

  SearchPageController get _controller => widget.controller;
  bool get _busy => _controller.isImageSearching || _isPicking;
  bool get _hasImage =>
      _useUrl ? _parseHttpUrl(_urlController.text) != null : _imageFile != null;

  Duration get _transition => MediaQuery.disableAnimationsOf(context)
      ? Duration.zero
      : const Duration(milliseconds: 300);

  @override
  void initState() {
    super.initState();
    _urlController.addListener(_onUrlChanged);
  }

  @override
  void dispose() {
    _previewDebounce?.cancel();
    _urlController.dispose();
    _urlFocus.dispose();
    _pageScroll.dispose();
    _sourceScroll.dispose();
    _resultScroll.dispose();
    super.dispose();
  }

  void _resetResults() {
    _controller.clearImageSearchState();
    _inputError = null;
  }

  void _onUrlChanged() {
    final value = _urlController.text.trim();
    // Ignore cursor moves so they do not clear active results.
    if (value == _lastUrlText) return;
    _lastUrlText = value;
    _previewDebounce?.cancel();
    setState(() {
      _resetResults();
      _previewUrl = '';
    });
    if (_parseHttpUrl(value) == null) return;
    _previewDebounce = Timer(const Duration(milliseconds: 500), () {
      if (mounted) setState(() => _previewUrl = value);
    });
  }

  void _changeSource(bool useUrl) {
    if (_busy || _useUrl == useUrl) return;
    _previewDebounce?.cancel();
    _urlFocus.unfocus();
    setState(() {
      _useUrl = useUrl;
      _resetResults();
      _previewUrl = _parseHttpUrl(_urlController.text) != null
          ? _urlController.text.trim()
          : '';
    });
  }

  Future<void> _pasteUrl() async {
    if (_busy) return;
    try {
      final text =
          (await Clipboard.getData(Clipboard.kTextPlain))?.text?.trim();
      if (!mounted || _busy || !_useUrl) return;
      if (text == null || text.isEmpty) {
        setState(() => _inputError = 'No image link on the clipboard');
        return;
      }
      _urlController.text = text;
      if (!_hasImage) {
        setState(() => _inputError = 'Enter an image link that starts with https:// or http://');
      }
    } catch (_) {
      if (mounted) setState(() => _inputError = 'Couldn\'t read the clipboard. Paste the link yourself');
    }
  }

  Future<void> _pickImage() async {
    if (_busy) return;
    setState(() {
      _isPicking = true;
      _inputError = null;
    });
    try {
      final image = await _picker.pickImage(
        source: ImageSource.gallery,
        // Asking for metadata would need access to the whole photo library.
        requestFullMetadata: false,
      );
      if (image == null) return;
      final file = File(image.path);
      if (await file.length() > 25 * 1024 * 1024) {
        if (mounted) setState(() => _inputError = 'That image is over 25 MB. Choose a smaller one');
        return;
      }
      if (!mounted) return;
      setState(() {
        _resetResults();
        _imageFile = file;
      });
    } catch (_) {
      if (mounted) setState(() => _inputError = 'Couldn\'t read the image. Choose it again and check photo permissions');
    } finally {
      if (mounted) setState(() => _isPicking = false);
    }
  }

  Future<void> _search() async {
    if (_busy) return;
    if (!_hasImage) {
      setState(() => _inputError = 'Enter a valid HTTP or HTTPS image link');
      _urlFocus.requestFocus();
      return;
    }
    _previewDebounce?.cancel();
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _inputError = null;
      _userScrolledDuringSearch = false;
      if (_useUrl) _previewUrl = _urlController.text.trim();
    });
    final search = _useUrl
        ? _controller.searchImageByUrl(_urlController.text.trim())
        : _controller.searchImageByFile(_imageFile!);
    WidgetsBinding.instance.addPostFrameCallback((_) => _revealResults());
    await search;
    if (mounted && !_userScrolledDuringSearch) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _revealResults());
    }
  }

  void _revealResults() {
    if (!mounted) return;
    if (_resultScroll.hasClients) {
      if (_transition == Duration.zero) {
        _resultScroll.jumpTo(0);
      } else {
        _resultScroll.animateTo(0,
            duration: _transition, curve: Curves.easeOutCubic);
      }
    } else {
      final resultsContext = _resultsKey.currentContext;
      if (resultsContext != null) {
        Scrollable.ensureVisible(resultsContext,
            duration: _transition, curve: Curves.easeOutCubic);
      }
    }
  }

  Future<void> _openExternal(Uri uri) async {
    try {
      if (await launchUrl(uri, mode: LaunchMode.externalApplication)) return;
    } catch (_) {
      // Fall through to the shared error message.
    }
    if (!mounted) return;
    KazumiDialog.showToast(context: context, message: 'Couldn\'t open the link. Try again later');
  }

  void _showHelp() {
    KazumiDialog.show<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.image_search_rounded),
        title: const Text('Get better matches'),
        content: const SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 16,
            children: [
              Text('Use a full, uncropped screenshot from the show. Avoid black bars, subtitles, watermarks and collages.'),
              Text('Drawings, manga and heavily cropped images usually won\'t match. Compare the picture or preview clip to be sure.'),
              Text('Matching is by trace.moe. Your image or link is sent to that service when you start.'),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => _openExternal(Uri.parse('https://trace.moe')),
            child: const Text('Visit trace.moe'),
          ),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Got it')),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      backgroundColor: colors.surface,
      appBar: SysAppBar(
        backgroundColor: colors.surface,
        actions: [
          IconButton(
              onPressed: _showHelp,
              tooltip: 'Image search tips',
              icon: const Icon(Icons.help_outline_rounded)),
        ],
      ),
      body: SafeArea(
        top: false,
        child: NotificationListener<UserScrollNotification>(
            onNotification: (notification) {
              if (_controller.isImageSearching &&
                  notification.direction != ScrollDirection.idle) {
                _userScrolledDuringSearch = true;
              }
              return false;
            },
            child: LayoutBuilder(
              builder: (context, constraints) => Observer(
                builder: (context) => ScrollConfiguration(
                  behavior: ScrollConfiguration.of(context)
                      .copyWith(scrollbars: false),
                  child: _buildContent(context, constraints),
                ),
              ),
            )),
      ),
    );
  }

  Widget _buildContent(BuildContext context, BoxConstraints constraints) {
    final window = MediaQuery.sizeOf(context);
    final textScale = MediaQuery.textScalerOf(context).scale(16) / 16;
    final splitLayout = constraints.maxWidth >= 840 ||
        (constraints.maxWidth >= 600 &&
            window.width > window.height &&
            textScale < 1.5);
    final padding = constraints.maxWidth < 600 ? 16.0 : 24.0;
    final searching = _controller.isImageSearching;
    final error = _controller.imageSearchError;
    final results = _controller.imageSearchResults.toList()
      ..sort((a, b) => (b.similarity ?? 0).compareTo(a.similarity ?? 0));
    final showResults = searching || results.isNotEmpty || error.isNotEmpty;
    final short = constraints.maxHeight < 440;
    // Keep the form scrollable when the keyboard consumes most of the height.
    final pinAction =
        splitLayout && (showResults || short) && constraints.maxHeight >= 240;
    final source = _buildSource(context, searching, showResults,
        short: short, inlineAction: !pinAction);
    final resultContent = showResults
        ? _ImageSearchResults(
            results: results,
            searching: searching,
            error: error,
            onRetry: _hasImage ? _search : null,
            onSelect: (title) => context.pop(title),
            onPreview: _openExternal,
          )
        : null;
    if (splitLayout) {
      final contentWidth = constraints.maxWidth.clamp(0.0, 1440.0);
      final inset = (constraints.maxWidth - contentWidth) / 2 + padding;
      // Keep the right gutter inside the viewport for edge scrolling.
      return Center(
        child: Padding(
          padding: EdgeInsets.fromLTRB(inset, 0, showResults ? 0 : inset, 16),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 24,
            children: [
              SizedBox(
                width: showResults
                    ? ((constraints.maxWidth - padding * 2 - 24) * .36)
                        .clamp(264.0, 400.0)
                    : (constraints.maxWidth - padding * 2).clamp(0.0, 520.0),
                child: _buildSourcePane(source,
                    action: pinAction ? _buildPrimaryAction(searching) : null),
              ),
              if (resultContent != null)
                Expanded(
                  child: Scrollbar(
                    controller: _resultScroll,
                    child: SingleChildScrollView(
                      key: const PageStorageKey('image-search-results'),
                      controller: _resultScroll,
                      padding: EdgeInsets.only(right: inset, bottom: 8),
                      child: resultContent,
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return Scrollbar(
      controller: _pageScroll,
      child: SingleChildScrollView(
        key: const PageStorageKey('image-search-page'),
        controller: _pageScroll,
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: EdgeInsets.fromLTRB(padding, 0, padding, 24),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: showResults ? 640 : 520),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 24,
              children: [
                source,
                if (resultContent != null)
                  SizedBox(key: _resultsKey, child: resultContent),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSourcePane(Widget source, {Widget? action}) {
    final scrollable = Scrollbar(
      controller: _sourceScroll,
      child: SingleChildScrollView(
        key: const PageStorageKey('image-search-source'),
        controller: _sourceScroll,
        padding: EdgeInsets.only(bottom: action == null ? 0 : 16),
        child: source,
      ),
    );
    // Preserve input focus when the keyboard changes button placement.
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Flexible(
            fit: action == null ? FlexFit.loose : FlexFit.tight,
            child: scrollable),
        if (action != null) action,
      ],
    );
  }

  Widget _buildSource(BuildContext context, bool searching, bool showResults,
      {required bool short, required bool inlineAction}) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final busy = searching || _isPicking;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(
            showResults
                ? 'Search by image'
                : short
                    ? 'Find a title from a screenshot'
                    : 'Which show\nis this from?',
            style:
                (showResults || short ? type.headlineSmall : type.displaySmall)
                    ?.copyWith(
                        fontWeight: FontWeight.w700, color: colors.onSurface),
          ),
        ),
        SizedBox(height: short ? 12 : 24),
        _ImageSourceSelector(
            useUrl: _useUrl, enabled: !busy, onChanged: _changeSource),
        const SizedBox(height: 16),
        if (_useUrl) ...[
          TextField(
            controller: _urlController,
            focusNode: _urlFocus,
            readOnly: busy,
            keyboardType: TextInputType.url,
            textInputAction: TextInputAction.search,
            autocorrect: false,
            enableSuggestions: false,
            onSubmitted: (_) => _search(),
            onTapOutside: (_) => _urlFocus.unfocus(),
            decoration: InputDecoration(
              labelText: 'Image link',
              hintText: 'https://…',
              filled: true,
              fillColor: colors.surfaceContainerLow,
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              suffixIcon: IconButton(
                onPressed: busy ? null : _pasteUrl,
                tooltip: 'Paste an image link',
                icon: const Icon(Icons.content_paste_rounded),
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text('Use a direct HTTP or HTTPS image address',
              style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
          if (_previewUrl.isNotEmpty) ...[
            const SizedBox(height: 16),
            _buildPreview(short: short),
          ],
        ] else ...[
          if (_imageFile != null)
            _buildPreview(short: short)
          else
            Padding(
              padding: EdgeInsets.symmetric(
                  horizontal: 16, vertical: short ? 12 : 24),
              child: short
                  ? Row(children: [
                      const _ImageSearchEmblem(size: 48),
                      const SizedBox(width: 12),
                      Expanded(
                          child: Text('Screenshot preview',
                              style: type.titleMedium
                                  ?.copyWith(color: colors.onSurfaceVariant))),
                    ])
                  : Column(
                      children: [
                        const _ImageSearchEmblem(size: 72),
                        const SizedBox(height: 12),
                        Text('Screenshot preview',
                            textAlign: TextAlign.center,
                            style: type.titleMedium
                                ?.copyWith(color: colors.onSurfaceVariant)),
                      ],
                    ),
            ),
          const SizedBox(height: 8),
          if (_imageFile != null)
            Row(
              children: [
                Expanded(
                    child: Text(path.basename(_imageFile!.path),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: type.bodySmall
                            ?.copyWith(color: colors.onSurfaceVariant))),
                TextButton.icon(
                    onPressed: busy ? null : _pickImage,
                    label: const Text('Change screenshot'),
                    icon: const Icon(Icons.swap_horiz_rounded, size: 20)),
              ],
            )
          else
            Text('JPG, PNG or WebP · up to 25 MB',
                textAlign: TextAlign.center,
                style:
                    type.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
        ],
        if (_inputError != null) ...[
          const SizedBox(height: 12),
          Semantics(
              liveRegion: true,
              child: Text(_inputError!,
                  style: type.bodyMedium?.copyWith(color: colors.error))),
        ],
        const SizedBox(height: 16),
        if (inlineAction) _buildPrimaryAction(searching),
        const SizedBox(height: 12),
        Text('Anime screenshots matched by trace.moe',
            textAlign: TextAlign.center,
            style: type.bodySmall?.copyWith(color: colors.onSurfaceVariant)),
        if (!showResults && !short) ...[
          const SizedBox(height: 24),
          const _ScreenshotTip(),
        ],
      ],
    );
  }

  Widget _buildPrimaryAction(bool searching) {
    final colors = Theme.of(context).colorScheme;
    final type = Theme.of(context).textTheme;
    final busy = searching || _isPicking;
    final selecting = !_useUrl && _imageFile == null;
    return FilledButton.icon(
      key: const ValueKey('image-search-primary'),
      onPressed: busy
          ? null
          : selecting
              ? _pickImage
              : _hasImage
                  ? _search
                  : null,
      style: StateActionButton.styleOf(context, medium: true).copyWith(
        minimumSize: const WidgetStatePropertyAll(Size.fromHeight(56)),
        textStyle: WidgetStatePropertyAll(
            type.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
      ),
      icon: searching || _isPicking
          ? LoadingIndicator(size: 24, color: colors.onSurfaceVariant)
          : Icon(_hasImage
              ? Icons.image_search_rounded
              : Icons.add_photo_alternate_outlined),
      label: Text(searching
          ? 'Matching'
          : _isPicking
              ? 'Reading image'
              : selecting
                  ? 'Choose screenshot'
                  : _useUrl
                      ? 'Start'
                      : 'Match this screenshot'),
    );
  }

  Widget _buildPreview({required bool short}) {
    final colors = Theme.of(context).colorScheme;
    Widget fallback(BuildContext context, Object error, StackTrace? stack) =>
        const Center(
            child: Padding(
          padding: EdgeInsets.all(16),
          child: Text('Can\'t preview this\nYou can still try it, or choose another', textAlign: TextAlign.center),
        ));
    return Semantics(
      label: 'Full screenshot to match',
      image: true,
      child: Container(
        height: short ? 136 : 208,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
            color: colors.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24)),
        child: _useUrl
            ? Image.network(_previewUrl,
                fit: BoxFit.contain,
                errorBuilder: fallback,
                loadingBuilder: (context, child, progress) => progress == null
                    ? child
                    : const Center(
                        child: LoadingIndicator(semanticsLabel: 'Loading screenshot')))
            : Image.file(_imageFile!,
                fit: BoxFit.contain, errorBuilder: fallback),
      ),
    );
  }
}
