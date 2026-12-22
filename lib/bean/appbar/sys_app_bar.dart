import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_modular/flutter_modular.dart';
import 'package:kazumi/bean/widget/glass.dart';

class SysAppBar extends StatelessWidget implements PreferredSizeWidget {
  final double? toolbarHeight;
  final Widget? title;
  final Color? backgroundColor;
  final List<Widget>? actions;
  final Widget? leading;

  /// A tab's own page: large title on the left, as in Apple's apps.
  final bool large;

  const SysAppBar({
    super.key,
    this.toolbarHeight,
    this.title,
    this.backgroundColor,
    this.actions,
    this.leading,
    this.large = false,
  });

  @override
  Widget build(BuildContext context) {
    final appBarLeading =
        leading ??
        ((ModalRoute.of(context)?.impliesAppBarDismissal ?? false)
            ? GlassIconButton.back(() => context.maybePop())
            : null);

    return AppBar(
      toolbarHeight: preferredSize.height,
      scrolledUnderElevation: 0.0,
      title: title,
      titleTextStyle: large ? Theme.of(context).textTheme.headlineMedium : null,
      titleSpacing: large ? 20 : null,
      centerTitle: !large,
      actions: actions,
      leading: appBarLeading != null ? Center(child: appBarLeading) : null,
      backgroundColor: backgroundColor,
      automaticallyImplyLeading: false,
      leadingWidth: 68,
      // On iPhone the status bar text follows statusBarBrightness.
      systemOverlayStyle: Theme.of(context).brightness == Brightness.light
          ? SystemUiOverlayStyle.dark
          : SystemUiOverlayStyle.light,
    );
  }

  @override
  Size get preferredSize => Size.fromHeight(toolbarHeight ?? kToolbarHeight);
}
