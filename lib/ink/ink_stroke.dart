import 'dart:ui';

/// One sampled pen position within a stroke.
class InkPoint {
  const InkPoint(this.position, this.timeMs);

  final Offset position;

  /// Milliseconds since the Unix epoch when this point was sampled.
  final int timeMs;
}

/// One continuous pen-down to pen-up movement.
class InkStroke {
  final List<InkPoint> _points = [];

  List<InkPoint> get points => List.unmodifiable(_points);

  void add(InkPoint point) => _points.add(point);
}
