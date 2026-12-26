import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:kazumi/bean/dialog/adaptive_bottom_sheet.dart';
import 'package:kazumi/utils/theme.dart';

/// Lets someone mix any colour, starting from [initial]. Null when dismissed.
Future<Color?> showAccentPicker(BuildContext context, Color initial) =>
    showAdaptiveBottomSheet<Color>(
      context: context,
      useRootNavigator: true,
      maxHeightFactor: 0.9,
      color: Theme.of(context).colorScheme.surfaceContainerLow,
      builder: (context) => AccentPickerSheet(initial: initial),
    );

String _hex(Color color) => (color.toARGB32() & 0xFFFFFF)
    .toRadixString(16)
    .padLeft(6, '0')
    .toUpperCase();

class AccentPickerSheet extends StatefulWidget {
  const AccentPickerSheet({super.key, required this.initial});

  final Color initial;

  @override
  State<AccentPickerSheet> createState() => _AccentPickerSheetState();
}

class _AccentPickerSheetState extends State<AccentPickerSheet> {
  late HSVColor _colour = HSVColor.fromColor(widget.initial);
  late final _code = TextEditingController(text: _hex(widget.initial));

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  void _pick(HSVColor colour) {
    setState(() => _colour = colour);
    _code.text = _hex(colour.toColor());
  }

  void _typed(String code) {
    if (code.length != 6) return;
    final typed = HSVColor.fromColor(
      Color(0xFF000000 | int.parse(code, radix: 16)),
    );
    // Greys have no hue of their own, so keep the one that was chosen.
    setState(
      () =>
          _colour = typed.saturation == 0 ? typed.withHue(_colour.hue) : typed,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final colour = _colour.toColor();
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        4,
        20,
        20 +
            MediaQuery.viewPaddingOf(context).bottom +
            MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Custom colour',
                  style: theme.textTheme.headlineSmall,
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: colour,
                  foregroundColor: inkOn(colour),
                ),
                onPressed: () => Navigator.of(context).pop(colour),
                child: const Text('Use colour'),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _TouchArea(
            label: 'Colour',
            value: '#${_hex(colour)}',
            thumb: Offset(_colour.hue / 360, 1 - _colour.saturation),
            colour: colour,
            height: 230,
            radius: 22,
            painter: _FieldPainter(_colour.value),
            onTouch: (at) => _pick(
              _colour
                  .withHue((at.dx * 360).clamp(0, 359.99))
                  .withSaturation(1 - at.dy),
            ),
          ),
          const SizedBox(height: 18),
          _TouchArea(
            label: 'Brightness',
            value: '${(_colour.value * 100).round()}%',
            thumb: Offset(_colour.value, 0.5),
            colour: colour,
            height: 36,
            radius: 18,
            painter: _BrightnessPainter(_colour.withValue(1).toColor()),
            onTouch: (at) => _pick(_colour.withValue(at.dx)),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _code,
            onChanged: _typed,
            autocorrect: false,
            enableSuggestions: false,
            textCapitalization: TextCapitalization.characters,
            inputFormatters: [
              FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')),
              LengthLimitingTextInputFormatter(6),
              TextInputFormatter.withFunction(
                (_, value) => value.copyWith(text: value.text.toUpperCase()),
              ),
            ],
            decoration: InputDecoration(
              prefixText: '# ',
              labelText: 'Colour code',
              filled: true,
              fillColor: colors.surfaceContainerHighest,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(16),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A painted area with a ring to drag. It takes the finger from the moment it
/// lands, so the sheet around it stays put.
class _TouchArea extends StatelessWidget {
  const _TouchArea({
    required this.label,
    required this.value,
    required this.thumb,
    required this.colour,
    required this.height,
    required this.radius,
    required this.painter,
    required this.onTouch,
  });

  final String label;
  final String value;

  /// Where the ring sits, and what [onTouch] gets: 0 to 1 both ways.
  final Offset thumb;
  final Color colour;
  final double height;
  final double radius;
  final CustomPainter painter;
  final ValueChanged<Offset> onTouch;

  static const _ring = 30.0;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: label,
      value: value,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, height);
          void touch(PointerEvent event) => onTouch(
            Offset(
              (event.localPosition.dx / size.width).clamp(0.0, 1.0),
              (event.localPosition.dy / size.height).clamp(0.0, 1.0),
            ),
          );
          // The ring stays inside the shape's rounded ends.
          double along(double at, double length) =>
              (at * length).clamp(_ring / 2 + 3, length - _ring / 2 - 3) -
              _ring / 2;
          return RawGestureDetector(
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: touch,
              onPointerMove: touch,
              child: SizedBox.fromSize(
                size: size,
                child: Stack(
                  children: [
                    Positioned.fill(
                      child: ClipRSuperellipse(
                        borderRadius: BorderRadius.circular(radius),
                        child: CustomPaint(painter: painter),
                      ),
                    ),
                    Positioned(
                      left: along(thumb.dx, size.width),
                      top: along(thumb.dy, size.height),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: colour,
                          border: Border.all(color: Colors.white, width: 3),
                          boxShadow: const [
                            BoxShadow(color: Color(0x59000000), blurRadius: 6),
                          ],
                        ),
                        child: const SizedBox.square(dimension: _ring),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Every hue from side to side, paler towards the bottom.
class _FieldPainter extends CustomPainter {
  const _FieldPainter(this.brightness);

  final double brightness;

  static final _hues = [
    for (var hue = 0; hue <= 360; hue += 60)
      HSVColor.fromAHSV(1, hue % 360.0, 1, 1).toColor(),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas
      ..drawRect(
        area,
        Paint()..shader = LinearGradient(colors: _hues).createShader(area),
      )
      ..drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00FFFFFF), Color(0xFFFFFFFF)],
          ).createShader(area),
      )
      ..drawRect(
        area,
        Paint()..color = Colors.black.withValues(alpha: 1 - brightness),
      );
  }

  @override
  bool shouldRepaint(_FieldPainter old) => old.brightness != brightness;
}

class _BrightnessPainter extends CustomPainter {
  const _BrightnessPainter(this.full);

  final Color full;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          colors: [Colors.black, full],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_BrightnessPainter old) => old.full != full;
}
