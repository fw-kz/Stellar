import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:kazumi/utils/theme.dart';

/// A show's logo and a line about it, above its buttons.
///
/// The big card on Discover is a smaller copy of the top of the show's page.
/// Both use this, so that the logo stays put while one grows into the other.
class TitleBlock extends StatelessWidget {
  const TitleBlock({
    super.key,
    required this.title,
    required this.line,
    required this.buttons,
  });

  final Widget title;
  final String line;

  /// A row of [buttonHeight].
  final Widget buttons;

  static const buttonHeight = 50.0;

  /// A round button beside the main one, and the gap between them.
  static const sideButton = buttonHeight + 12;
  static const _inset = 18.0;
  static const _gap = 14.0;

  @override
  Widget build(BuildContext context) {
    final screen = MediaQuery.sizeOf(context).width;
    return LayoutBuilder(
      builder: (context, box) {
        // Everything sits as high as on the card, in proportion to the width.
        // Not quite on a phone held sideways, which has no height to spare.
        final scale =
            math.min(box.maxWidth / AppDesign.featuredWidth(screen), 1.12);
        final under = (_inset + buttonHeight / 2) * scale - buttonHeight / 2;
        final over =
            (_inset + buttonHeight + _gap) * scale - under - buttonHeight;
        return Column(
          mainAxisAlignment: MainAxisAlignment.end,
          children: [
            Flexible(
              child: FittedBox(
                alignment: Alignment.bottomCenter,
                child: SizedBox(
                  width: screen,
                  child: Column(
                    children: [
                      title,
                      const SizedBox(height: 10),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 24),
                        child: Text(
                          line,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: Color(0xE6FFFFFF),
                              fontSize: 14,
                              fontWeight: FontWeight.w500),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(_inset, over, _inset, under),
              child: SizedBox(height: buttonHeight, child: buttons),
            ),
          ],
        );
      },
    );
  }
}
