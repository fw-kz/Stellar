import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/edge_blur.dart';
import 'package:kazumi/bean/widget/glass.dart';
import 'package:kazumi/bean/widget/symbols.dart';
import 'package:kazumi/pages/popular/discover_rows.dart';

/// The list behind the Categories button, over a blurred page.
Future<String?> showCategorySheet(BuildContext context) =>
    showGeneralDialog<String>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Close categories',
      barrierColor: const Color(0x99000000),
      transitionDuration: const Duration(milliseconds: 220),
      transitionBuilder: (_, animation, _, child) => FadeTransition(
        opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
        child: child,
      ),
      pageBuilder: (context, _, _) => const _CategoryList(),
    );

class _CategoryList extends StatelessWidget {
  const _CategoryList();

  @override
  Widget build(BuildContext context) {
    final safe = MediaQuery.viewPaddingOf(context);
    final style = Theme.of(context)
        .textTheme
        .titleLarge
        ?.copyWith(color: Colors.white, fontWeight: FontWeight.w500);
    return BackdropFilter(
      filter: ui.ImageFilter.blur(sigmaX: 30, sigmaY: 30),
      child: Material(
        type: MaterialType.transparency,
        child: Stack(
          children: [
            Positioned.fill(
              child: EdgeBlur(
                top: safe.top + 24,
                bottom: safe.bottom + 110,
                color: Colors.black,
                child: ListView(
                  padding: EdgeInsets.only(
                      top: safe.top + 40, bottom: safe.bottom + 120),
                  children: [
                    for (final genre in discoverGenres)
                      InkWell(
                        onTap: () => Navigator.of(context).pop(genre),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          child: Text(genre,
                              textAlign: TextAlign.center, style: style),
                        ),
                      ),
                  ],
                ),
              ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: safe.bottom + 18,
              child: Center(
                child: GlassIconButton(
                  icon: SF.close,
                  symbol: 'xmark',
                  label: 'Close',
                  size: 56,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
