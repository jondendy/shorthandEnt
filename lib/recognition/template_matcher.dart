import 'dart:ui' show Offset;

import 'geometry.dart';

/// The best match for a stroke, with how far away it was.
/// Smaller [distance] means a closer match.
class ShapeMatch {
  const ShapeMatch(this.label, this.distance);

  final String label;
  final double distance;

  @override
  String toString() => 'ShapeMatch($label, ${distance.toStringAsFixed(3)})';
}

/// Compares strokes with stored templates by shape and direction.
///
/// Rotation is not corrected, so a stroke pointing left does not match one
/// pointing right. Scale and position are ignored.
class TemplateMatcher {
  TemplateMatcher({this.samples = 32, this.threshold = 0.25})
      : assert(samples >= 2);

  /// Points each stroke is resampled to before comparison.
  final int samples;

  /// Largest acceptable mean distance. Strokes further away return no match.
  final double threshold;

  final List<_Template> _templates = [];

  int get templateCount => _templates.length;

  void addTemplate(String label, List<Offset> stroke) {
    _templates.add(_Template(label, prepare(stroke, samples)));
  }

  void clear() => _templates.clear();

  /// Returns the closest template, or null if there are none or the closest
  /// is further than [threshold].
  ShapeMatch? match(List<Offset> stroke) {
    if (_templates.isEmpty) return null;

    final probe = prepare(stroke, samples);
    ShapeMatch? best;
    for (final t in _templates) {
      final d = meanDistance(probe, t.points);
      if (best == null || d < best.distance) {
        best = ShapeMatch(t.label, d);
      }
    }
    return best!.distance <= threshold ? best : null;
  }
}

class _Template {
  _Template(this.label, this.points);

  final String label;
  final List<Offset> points;
}
