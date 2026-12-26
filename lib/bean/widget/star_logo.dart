import 'dart:ui' as ui;

import 'package:flutter/material.dart';

/// The app's star: clear glass in front of a solid white disc.
class StarLogo extends StatelessWidget {
  const StarLogo({super.key, this.size = 40});

  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Starumi',
        image: true,
        child: CustomPaint(size: Size.square(size), painter: const _Star()),
      );
}

class _Star extends CustomPainter {
  const _Star();

  /// The outline, drawn in an 860-unit square that starts at (106, 122).
  static Path _outline(double size) {
    final path = Path()
      ..moveTo(394.9, 217.6)
      ..cubicTo(407.21, 192.32, 431.67, 175.17, 459.63, 172.23)
      ..cubicTo(487.59, 169.28, 515.09, 180.95, 532.4, 203.1)
      ..lineTo(600.6, 290.4)
      ..cubicTo(610.49, 303.05, 624.9, 311.36, 640.8, 313.6)
      ..lineTo(750.5, 329)
      ..cubicTo(778.33, 332.92, 802.18, 350.89, 813.61, 376.57)
      ..cubicTo(825.03, 402.25, 822.42, 432, 806.7, 455.3)
      ..lineTo(744.8, 547.1)
      ..cubicTo(735.78, 560.43, 732.3, 576.75, 735.1, 592.6)
      ..lineTo(754.4, 701.6)
      ..cubicTo(759.29, 729.29, 749.56, 757.55, 728.66, 776.36)
      ..cubicTo(707.75, 795.17, 678.63, 801.88, 651.6, 794.1)
      ..lineTo(545.2, 763.6)
      ..cubicTo(529.75, 759.18, 513.18, 760.94, 499, 768.5)
      ..lineTo(401.2, 820.5)
      ..cubicTo(376.37, 833.69, 346.5, 833.16, 322.16, 819.09)
      ..cubicTo(297.82, 805.02, 282.45, 779.4, 281.5, 751.3)
      ..lineTo(277.6, 640.7)
      ..cubicTo(277.05, 624.62, 270.28, 609.38, 258.7, 598.2)
      ..lineTo(179, 521.3)
      ..cubicTo(158.79, 501.77, 150.07, 473.2, 155.93, 445.72)
      ..cubicTo(161.78, 418.23, 181.39, 395.7, 207.8, 386.1)
      ..lineTo(311.9, 348.2)
      ..cubicTo(327, 342.7, 339.36, 331.55, 346.4, 317.1)
      ..close();
    final scale = size / 860;
    return path.transform((Matrix4.diagonal3Values(scale, scale, 1)
          ..translateByDouble(-106, -122, 0, 1))
        .storage);
  }

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final star = _outline(side);
    final bounds = star.getBounds();
    final centre = Offset(side * 0.6372, side * 0.6116);
    final radius = side * 0.3047;

    canvas.saveLayer(Offset.zero & size, Paint());
    canvas.drawCircle(centre, radius, Paint()..color = Colors.white);
    // Where the star covers the disc, its glass bends and softens it.
    canvas.drawPath(star, Paint()..blendMode = BlendMode.clear);
    canvas.restore();

    canvas.save();
    canvas.clipPath(star);
    canvas.drawCircle(
      centre + Offset(side * 0.02, side * 0.02),
      radius * 0.94,
      Paint()
        ..color = const Color(0xC7FFFFFF)
        ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.022),
    );
    canvas.drawPath(
      star,
      Paint()
        ..shader = ui.Gradient.linear(
          bounds.topLeft,
          bounds.bottomRight,
          const [Color(0x5CFFFFFF), Color(0x1FFFFFFF)],
        ),
    );
    canvas.restore();

    canvas.drawPath(
      star,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = side * 0.022
        ..shader = ui.Gradient.linear(
          bounds.topLeft,
          bounds.bottomRight,
          const [Color(0xF2FFFFFF), Color(0x59FFFFFF), Color(0xD9FFFFFF)],
          const [0, 0.5, 1],
        ),
    );
  }

  @override
  bool shouldRepaint(_Star oldDelegate) => false;
}
