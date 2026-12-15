import 'dart:ui' show Offset;

/// Pixels either side of the baseline that count as touching it. Small
/// wobbles at the start or end of a stroke fall inside this band.
const double baselineBand = 6.0;

/// Where a stroke sits against the baseline (the dashed line).
class BaselineFeatures {
  const BaselineFeatures({required this.startSide, required this.crosses});

  /// Side the stroke leaves the baseline on: +1 above, -1 below, and 0 if it
  /// never leaves the band. Only the first part of the stroke decides this.
  final int startSide;

  /// True when the stroke passes clearly through the baseline.
  final bool crosses;
}

/// Works out [BaselineFeatures] for raw pad points. Screen y grows downward,
/// so a point above the baseline has a smaller y than [baselineY].
BaselineFeatures baselineFeatures(
  List<Offset> points,
  double baselineY, {
  double band = baselineBand,
}) {
  var startSide = 0;
  var sawAbove = false;
  var sawBelow = false;
  for (final p in points) {
    final up = baselineY - p.dy;
    if (up > band) {
      sawAbove = true;
      if (startSide == 0) startSide = 1;
    } else if (up < -band) {
      sawBelow = true;
      if (startSide == 0) startSide = -1;
    }
  }
  return BaselineFeatures(
    startSide: startSide,
    crosses: sawAbove && sawBelow,
  );
}
