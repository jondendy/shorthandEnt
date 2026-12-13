import 'dart:math' as math;
import 'dart:ui' show Offset;

/// Returns [count] points spaced evenly along the path through [points].
///
/// Every stroke becomes the same number of points, so strokes drawn at
/// different speeds can be compared point by point.
List<Offset> resample(List<Offset> points, int count) {
  assert(count >= 2, 'need at least two output points');
  if (points.isEmpty) return const [];
  if (points.length == 1) return List.filled(count, points.first);

  final total = _pathLength(points);
  if (total == 0) return List.filled(count, points.first);

  final interval = total / (count - 1);
  final result = <Offset>[points.first];
  // Working copy: new resampled points are inserted so that the next
  // segment starts from them, as in the $1 recogniser.
  final src = List<Offset>.of(points);
  var accumulated = 0.0;
  var i = 1;
  while (i < src.length) {
    final prev = src[i - 1];
    final cur = src[i];
    final d = (cur - prev).distance;
    if (d > 0 && accumulated + d >= interval) {
      final t = (interval - accumulated) / d;
      final q = Offset(
        prev.dx + t * (cur.dx - prev.dx),
        prev.dy + t * (cur.dy - prev.dy),
      );
      result.add(q);
      src.insert(i, q);
      accumulated = 0;
    } else {
      accumulated += d;
    }
    i++;
  }

  // Floating-point rounding can leave one point short, or one extra.
  while (result.length < count) {
    result.add(points.last);
  }
  return result.length == count ? result : result.sublist(0, count);
}

/// Scales the points so their larger side spans 1, and moves their centre to
/// the origin. Scale and position stop mattering; shape and direction do not.
List<Offset> normalise(List<Offset> points) {
  if (points.isEmpty) return const [];

  var minX = double.infinity;
  var minY = double.infinity;
  var maxX = double.negativeInfinity;
  var maxY = double.negativeInfinity;
  var sumX = 0.0;
  var sumY = 0.0;
  for (final p in points) {
    minX = math.min(minX, p.dx);
    minY = math.min(minY, p.dy);
    maxX = math.max(maxX, p.dx);
    maxY = math.max(maxY, p.dy);
    sumX += p.dx;
    sumY += p.dy;
  }

  final size = math.max(maxX - minX, maxY - minY);
  if (size == 0) {
    return List.filled(points.length, Offset.zero);
  }
  final cx = sumX / points.length;
  final cy = sumY / points.length;
  return [
    for (final p in points) Offset((p.dx - cx) / size, (p.dy - cy) / size),
  ];
}

/// Resamples then normalises a raw stroke, ready for comparison.
List<Offset> prepare(List<Offset> rawStroke, int samples) =>
    normalise(resample(rawStroke, samples));

/// Mean distance between matching points of two prepared strokes.
double meanDistance(List<Offset> a, List<Offset> b) {
  assert(a.length == b.length, 'prepared strokes must have equal length');
  if (a.isEmpty) return 0;
  var total = 0.0;
  for (var i = 0; i < a.length; i++) {
    total += (a[i] - b[i]).distance;
  }
  return total / a.length;
}

double _pathLength(List<Offset> points) {
  var total = 0.0;
  for (var i = 1; i < points.length; i++) {
    total += (points[i] - points[i - 1]).distance;
  }
  return total;
}
