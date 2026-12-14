import 'dart:ui' show Offset;

import 'package:flutter/material.dart';

import '../recognition/geometry.dart';

/// One saved sample, drawn small, with a delete button.
class SampleThumb extends StatelessWidget {
  const SampleThumb({
    super.key,
    required this.points,
    required this.imported,
    required this.number,
    required this.onDelete,
  });

  final List<Offset> points;
  final bool imported;
  final int number;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 84,
      child: Column(
        children: [
          Stack(
            children: [
              Container(
                width: 84,
                height: 84,
                decoration: BoxDecoration(
                  border: Border.all(color: scheme.outlineVariant),
                  borderRadius: BorderRadius.circular(8),
                  color: imported
                      ? scheme.surfaceContainerHighest
                      : scheme.surface,
                ),
                child: CustomPaint(
                  painter: _ThumbPainter(points, scheme.onSurface),
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: IconButton(
                  tooltip: 'Delete sample',
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.close, size: 18),
                  onPressed: onDelete,
                ),
              ),
            ],
          ),
          Text(
            imported ? '#$number imported (75%)' : '#$number drawn',
            style: Theme.of(context).textTheme.labelSmall,
          ),
        ],
      ),
    );
  }
}

class _ThumbPainter extends CustomPainter {
  _ThumbPainter(this.points, this.color);

  final List<Offset> points;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.isEmpty) return;
    final centred = normalise(points);
    final scale = size.shortestSide * 0.8;
    Offset map(Offset p) => Offset(
          size.width / 2 + p.dx * scale,
          size.height / 2 + p.dy * scale,
        );

    final paint = Paint()
      ..color = color
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    final path = Path();
    final first = map(centred.first);
    path.moveTo(first.dx, first.dy);
    for (final p in centred.skip(1)) {
      final m = map(p);
      path.lineTo(m.dx, m.dy);
    }
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_ThumbPainter old) =>
      old.points != points || old.color != color;
}
