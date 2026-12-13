import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter/material.dart';

import 'ink_controller.dart';
import 'ink_stroke.dart';

/// Drawing surface. Pointer events go to [InkController]; this widget only
/// forwards them and paints what the controller holds.
///
/// [guides] are dotted horizontal lines, each given as a fraction of the pad
/// height from the top (0.5 is halfway down).
class InkPad extends StatelessWidget {
  const InkPad({super.key, required this.controller, this.guides = const []});

  final InkController controller;
  final List<double> guides;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => controller.pointerDown(e.pointer, e.localPosition),
      onPointerMove: (e) => controller.pointerMove(e.pointer, e.localPosition),
      onPointerUp: (e) => controller.pointerUp(e.pointer),
      onPointerCancel: (e) => controller.pointerUp(e.pointer),
      child: CustomPaint(
        painter: _InkPainter(controller, scheme.onSurface, scheme.outline, guides),
        size: Size.infinite,
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.controller, this.color, this.guideColor, this.guides)
      : super(repaint: controller);

  final InkController controller;
  final Color color;
  final Color guideColor;
  final List<double> guides;

  @override
  void paint(Canvas canvas, Size size) {
    for (final fraction in guides) {
      _drawDottedLine(canvas, size, size.height * fraction);
    }

    final paint = Paint()
      ..color = color
      ..strokeWidth = 4
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final active = controller.activeStroke;
    final strokes = [
      ...controller.strokes,
      if (active != null) active,
    ];
    for (final stroke in strokes) {
      _drawStroke(canvas, stroke, paint);
    }
  }

  void _drawDottedLine(Canvas canvas, Size size, double y) {
    final paint = Paint()
      ..color = guideColor
      ..strokeWidth = 1.5;
    const dash = 6.0;
    const gap = 5.0;
    var x = 0.0;
    while (x < size.width) {
      final end = math.min(x + dash, size.width);
      canvas.drawLine(Offset(x, y), Offset(end, y), paint);
      x += dash + gap;
    }
  }

  void _drawStroke(Canvas canvas, InkStroke stroke, Paint paint) {
    final points = stroke.points;
    if (points.isEmpty) return;

    // A single sample is a tap or dot; a path with no length draws nothing.
    if (points.length == 1) {
      canvas.drawCircle(
        points.first.position,
        paint.strokeWidth / 2,
        Paint()..color = paint.color,
      );
      return;
    }

    final path = Path()
      ..moveTo(points.first.position.dx, points.first.position.dy);
    for (final point in points.skip(1)) {
      path.lineTo(point.position.dx, point.position.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_InkPainter old) =>
      old.controller != controller ||
      old.color != color ||
      old.guideColor != guideColor ||
      old.guides != guides;
}
