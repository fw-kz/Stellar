import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/utils/theme.dart';

/// A page with a big bold title that scrolls away into a small centred one,
/// as in Apple's own apps.
class LargeTitlePage extends StatefulWidget {
  const LargeTitlePage({
    super.key,
    required this.title,
    required this.slivers,
    this.leading,
    this.trailing,
    this.storageKey,
    this.controller,
    this.keyboardDismissBehavior = ScrollViewKeyboardDismissBehavior.manual,
  });

  final String title;
  final List<Widget> slivers;
  final Widget? leading;
  final Widget? trailing;
  final String? storageKey;
  final ScrollController? controller;
  final ScrollViewKeyboardDismissBehavior keyboardDismissBehavior;

  @override
  State<LargeTitlePage> createState() => _LargeTitlePageState();
}

class _LargeTitlePageState extends State<LargeTitlePage> {
  static const _barHeight = 52.0;

  late final _controller = widget.controller ?? ScrollController();
  final _edge = ValueNotifier<double>(0);
  final _small = ValueNotifier<bool>(false);

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onScroll);
  }

  @override
  void dispose() {
    _controller.removeListener(_onScroll);
    if (widget.controller == null) _controller.dispose();
    _edge.dispose();
    _small.dispose();
    super.dispose();
  }

  void _onScroll() {
    final offset = _controller.offset;
    _edge.value = (offset / 24).clamp(0.0, 1.0);
    _small.value = offset > (widget.leading == null ? 40 : 94);
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    final safe = MediaQuery.paddingOf(context);
    // With a button in the corner the title sits on the line below it.
    final titleTop = safe.top + (widget.leading == null ? 8 : _barHeight + 12);
    final page = Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: ValueListenableBuilder(
              valueListenable: _edge,
              builder: (context, strength, child) => EdgeBlur(
                top: safe.top + _barHeight + 18,
                topOpacity: AlwaysStoppedAnimation(strength),
                child: child!,
              ),
              child: CustomScrollView(
                key: widget.storageKey == null
                    ? null
                    : PageStorageKey(widget.storageKey!),
                controller: _controller,
                keyboardDismissBehavior: widget.keyboardDismissBehavior,
                physics: const AlwaysScrollableScrollPhysics(
                    parent: BouncingScrollPhysics()),
                slivers: [
                  SliverPadding(
                    padding: EdgeInsets.fromLTRB(AppDesign.pageInset + safe.left,
                        titleTop, 72 + safe.right, 18),
                    sliver: SliverToBoxAdapter(
                      child: Semantics(
                        header: true,
                        child: Text(widget.title, style: text.displaySmall),
                      ),
                    ),
                  ),
                  ...widget.slivers,
                  SliverPadding(
                      padding: EdgeInsets.only(bottom: 24 + safe.bottom)),
                ],
              ),
            ),
          ),
          Positioned(
            top: safe.top,
            left: 12 + safe.left,
            right: 12 + safe.right,
            height: _barHeight,
            child: NavigationToolbar(
              leading: widget.leading == null
                  ? null
                  : Center(widthFactor: 1, child: widget.leading),
              middle: ValueListenableBuilder(
                valueListenable: _small,
                builder: (context, shown, _) => IgnorePointer(
                  child: ExcludeSemantics(
                    child: AnimatedOpacity(
                      opacity: shown ? 1 : 0,
                      duration: const Duration(milliseconds: 180),
                      child: Text(widget.title, style: text.titleMedium),
                    ),
                  ),
                ),
              ),
              trailing: widget.trailing == null
                  ? null
                  : Center(widthFactor: 1, child: widget.trailing),
            ),
          ),
        ],
      ),
    );
    // Lets a tap on the clock scroll back to the top.
    return PrimaryScrollController(
      controller: _controller,
      automaticallyInheritForPlatforms: const {},
      child: page,
    );
  }
}

/// Grouped cards down the page, no wider than is comfortable to read.
class SliverSettingsBody extends StatelessWidget {
  const SliverSettingsBody({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.paddingOf(context);
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(16 + safe.left, 0, 16 + safe.right, 0),
      sliver: SliverList.separated(
        itemCount: children.length,
        separatorBuilder: (_, _) => const SizedBox(height: 26),
        itemBuilder: (_, i) => Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: children[i],
          ),
        ),
      ),
    );
  }
}
