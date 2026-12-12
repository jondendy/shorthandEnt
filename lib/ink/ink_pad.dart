import 'package:flutter/material.dart';

import 'ink_controller.dart';
import 'ink_stroke.dart';

/// Drawing surface. Pointer events go to [InkController]; this widget only
/// forwards them and paints what the controller holds.
class InkPad extends StatelessWidget {
  const InkPad({super.key, required this.controller});

  final InkController controller;

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.opaque,
      onPointerDown: (e) => controller.pointerDown(e.pointer, e.localPosition),
      onPointerMove: (e) => controller.pointerMove(e.pointer, e.localPosition),
      onPointerUp: (e) => controller.pointerUp(e.pointer),
      onPointerCancel: (e) => controller.pointerUp(e.pointer),
      child: CustomPaint(
        painter: _InkPainter(
          controller,
          Theme.of(context).colorScheme.onSurface,
        ),
        size: Size.infinite,
      ),
    );
  }
}

class _InkPainter extends CustomPainter {
  _InkPainter(this.controller, this.color) : super(repaint: controller);

  final InkController controller;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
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
      old.controller != controller || old.color != color;
}
