import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/symbols.dart';

/// A large plain icon above a message.
class StateIcon extends StatelessWidget {
  const StateIcon(this.icon, {super.key, required this.size, this.color});

  final IconData icon;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
        child: SFIcon(
          icon,
          size: size,
          color: color ?? Theme.of(context).colorScheme.onSurfaceVariant,
        ),
      );
}

class StateActionButton extends StatelessWidget {
  const StateActionButton({
    super.key,
    required this.onPressed,
    required this.text,
    this.icon,
    this.reserveText,
  }) : _tonal = false;

  const StateActionButton.tonal({
    super.key,
    required this.onPressed,
    required this.text,
    this.icon,
    this.reserveText,
  }) : _tonal = true;

  final VoidCallback? onPressed;
  final String text;
  final IconData? icon;

  /// Reserves label space for a longer status without changing button size.
  final String? reserveText;
  final bool _tonal;

  /// Round at rest and squarer while pressed; [medium] is the 56dp size.
  static ButtonStyle styleOf(BuildContext context, {bool medium = false}) {
    return ButtonStyle(
      minimumSize: WidgetStatePropertyAll(Size(64, medium ? 56 : 48)),
      padding: WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: medium ? 24 : 16, vertical: 12)),
      shape: WidgetStateProperty.resolveWith((states) =>
          states.contains(WidgetState.pressed)
              ? RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(medium ? 12 : 8))
              : const StadiumBorder()),
      animationDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 200),
    );
  }

  @override
  Widget build(BuildContext context) {
    final button = _tonal ? FilledButton.tonalIcon : FilledButton.icon;
    final label = Text(text, textAlign: TextAlign.center);
    return button(
      onPressed: onPressed,
      style: styleOf(context),
      icon: icon == null ? null : SFIcon(icon, size: 20),
      label: reserveText == null
          ? label
          : Stack(
              alignment: Alignment.center,
              children: [
                Visibility(
                  visible: false,
                  maintainSize: true,
                  maintainState: true,
                  maintainAnimation: true,
                  child: Text(reserveText!, textAlign: TextAlign.center),
                ),
                label,
              ],
            ),
    );
  }
}
