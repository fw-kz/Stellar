import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/symbols.dart';

/// A see-through capsule button, one of a row of filters.
class GenrePill extends StatelessWidget {
  const GenrePill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.semanticsLabel,
    this.ink = Colors.white,
  });

  static const height = 38.0;

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final String? semanticsLabel;

  /// What it is drawn in, in several strengths.
  final Color ink;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(right: 9),
        child: Semantics(
          button: true,
          selected: selected,
          label: semanticsLabel,
          excludeSemantics: semanticsLabel != null,
          onTap: semanticsLabel == null ? null : onTap,
          child: Material(
            color: ink.withValues(alpha: selected ? 0.45 : 0.12),
            shape: StadiumBorder(
                side: BorderSide(
                    color: ink.withValues(alpha: 0.22), width: 0.7)),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 15),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      label,
                      style: Theme.of(context)
                          .textTheme
                          .labelLarge
                          ?.copyWith(color: ink),
                    ),
                    if (icon != null) ...[
                      const SizedBox(width: 5),
                      SFIcon(icon, size: 15, color: ink),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      );
}
