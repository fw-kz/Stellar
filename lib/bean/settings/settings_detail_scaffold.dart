import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/appbar/sys_app_bar.dart';
import 'package:kazumi/utils/theme.dart';

class SettingsPaneScope extends InheritedWidget {
  const SettingsPaneScope({
    super.key,
    required this.embedded,
    required this.showBackButton,
    required this.onBack,
    required super.child,
  });

  final bool embedded;
  final bool showBackButton;
  final VoidCallback onBack;

  static SettingsPaneScope? of(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SettingsPaneScope>();
  }

  @override
  bool updateShouldNotify(SettingsPaneScope oldWidget) {
    return embedded != oldWidget.embedded ||
        showBackButton != oldWidget.showBackButton ||
        onBack != oldWidget.onBack;
  }
}

/// Carries a page's name down to the list that shows it in large type.
class _LargeTitleScope extends InheritedWidget {
  const _LargeTitleScope({required this.title, required super.child});

  final Widget title;

  @override
  bool updateShouldNotify(_LargeTitleScope oldWidget) =>
      title != oldWidget.title;
}

/// The page's name in large type, scrolling with the page. Goes first in the
/// body of a [SettingsDetailScaffold]; takes no room unless it is `large`.
class LargeTitleHeading extends StatelessWidget {
  const LargeTitleHeading({
    super.key,
    this.inset = AppDesign.pageInset,
    this.subtitle,
  });

  /// Space to the left, on top of any padding the list already has.
  final double inset;

  /// A line about the page under its name.
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final scope =
        context.dependOnInheritedWidgetOfExactType<_LargeTitleScope>();
    if (scope == null) return const SizedBox.shrink();
    final theme = Theme.of(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(inset, 0, inset, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Semantics(
            header: true,
            child: DefaultTextStyle.merge(
              style: theme.textTheme.displaySmall,
              child: scope.title,
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: 4),
            Text(
              subtitle!,
              style: theme.textTheme.bodyMedium
                  ?.copyWith(color: theme.colorScheme.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }
}

class SettingsDetailScaffold extends StatefulWidget {
  const SettingsDetailScaffold({
    super.key,
    required this.title,
    required this.body,
    this.actions,
    this.leading,
    this.floatingActionButton,
    this.bottomNavigationBar,
    this.large = false,
  });

  final Widget title;
  final Widget body;
  final List<Widget>? actions;
  final Widget? leading;
  final Widget? floatingActionButton;
  final Widget? bottomNavigationBar;

  /// Starts with a [LargeTitleHeading] that shrinks into the bar when
  /// scrolled. The body has to include one.
  final bool large;

  @override
  State<SettingsDetailScaffold> createState() => _SettingsDetailScaffoldState();
}

class _SettingsDetailScaffoldState extends State<SettingsDetailScaffold> {
  final _scrolled = ValueNotifier<bool>(false);

  @override
  void dispose() {
    _scrolled.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leading = widget.leading;
    final actions = widget.actions;
    final title = widget.large
        ? ValueListenableBuilder(
            valueListenable: _scrolled,
            builder: (_, shown, child) => ExcludeSemantics(
              child: AnimatedOpacity(
                opacity: shown ? 1 : 0,
                duration: const Duration(milliseconds: 180),
                child: child,
              ),
            ),
            child: widget.title,
          )
        : widget.title;
    final scope = SettingsPaneScope.of(context);
    final PreferredSizeWidget appBar;

    if (scope != null && scope.embedded) {
      final paneLeading =
          leading ??
          ((scope.showBackButton ||
                  (ModalRoute.of(context)?.impliesAppBarDismissal ?? false))
              ? Center(child: GlassIconButton.back(scope.onBack))
              : null);
      appBar = AppBar(
        backgroundColor: Colors.transparent,
        scrolledUnderElevation: 0,
        automaticallyImplyLeading: false,
        toolbarHeight: 64,
        titleSpacing: paneLeading == null
            ? 24
            : NavigationToolbar.kMiddleSpacing,
        leadingWidth: 68,
        leading: paneLeading,
        title: title,
        titleTextStyle: Theme.of(context).textTheme.headlineSmall,
        actions: actions,
      );
    } else {
      appBar = SysAppBar(
        backgroundColor: widget.large ? Colors.transparent : null,
        title: title,
        actions: actions,
        leading:
            leading ??
            (scope == null ? null : GlassIconButton.back(scope.onBack)),
      );
    }

    final barBottom =
        appBar.preferredSize.height + MediaQuery.viewPaddingOf(context).top;

    // Keep routed panes opaque during transitions.
    return Scaffold(
      appBar: appBar,
      extendBodyBehindAppBar: widget.large,
      // Rows fade out under the title instead of being cut off.
      body: ScrollEdgeBlur(
        top: widget.large ? barBottom + 14 : 20,
        topInset: widget.large ? 0 : barBottom,
        onScroll: (offset) => _scrolled.value = offset > 44,
        child: widget.large
            ? _LargeTitleScope(title: widget.title, child: widget.body)
            : widget.body,
      ),
      floatingActionButton: widget.floatingActionButton,
      bottomNavigationBar: widget.bottomNavigationBar,
    );
  }
}
