import 'package:flutter/material.dart';
import 'package:kazumi/bean/widget/loading_indicator.dart';
import 'package:kazumi/bean/widget/symbols.dart';

/// The rounded field at the top of a page that can be searched.
class SearchField extends StatelessWidget {
  const SearchField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hint,
    required this.onChanged,
    this.onSubmitted,
    this.busy = false,
    this.trailing,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hint;

  /// Also called when the text is cleared.
  final ValueChanged<String> onChanged;
  final ValueChanged<String>? onSubmitted;

  /// Whether something is still being looked for.
  final bool busy;

  /// Shown while the field is empty.
  final Widget? trailing;

  static const _radius = BorderRadius.all(Radius.circular(22));

  void _clear() {
    controller.clear();
    onChanged('');
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final grey = theme.colorScheme.onSurfaceVariant;
    const border =
        OutlineInputBorder(borderRadius: _radius, borderSide: BorderSide.none);
    return ValueListenableBuilder(
      valueListenable: controller,
      builder: (context, value, _) => TextField(
        controller: controller,
        focusNode: focusNode,
        textInputAction: TextInputAction.search,
        autocorrect: false,
        style: theme.textTheme.bodyLarge,
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: theme.textTheme.bodyLarge?.copyWith(color: grey),
          isDense: true,
          filled: true,
          fillColor: theme.colorScheme.surfaceContainerHigh,
          contentPadding: const EdgeInsets.symmetric(vertical: 11),
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 8),
            child: SizedBox.square(
              dimension: 19,
              child: busy
                  ? const LoadingIndicator(size: 19)
                  : SFIcon(SF.search, size: 19, color: grey),
            ),
          ),
          prefixIconConstraints: const BoxConstraints(),
          suffixIcon: value.text.isEmpty
              ? trailing
              : SearchFieldButton(
                  icon: SF.clear,
                  label: 'Clear text',
                  onPressed: _clear,
                ),
          suffixIconConstraints: const BoxConstraints(),
          border: border,
          enabledBorder: border,
          focusedBorder: border,
        ),
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        onTapOutside: (_) => focusNode.unfocus(),
      ),
    );
  }
}

/// A small button at the end of a [SearchField].
class SearchFieldButton extends StatelessWidget {
  const SearchFieldButton({
    super.key,
    required this.icon,
    required this.label,
    required this.onPressed,
  });

  final IconData icon;
  final String label;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        excludeSemantics: true,
        onTap: onPressed,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onPressed,
          child: SizedBox(
            width: 46,
            height: 44,
            child: SFIcon(
              icon,
              size: 19,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
          ),
        ),
      );
}
