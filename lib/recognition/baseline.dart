import 'dart:ui' show Offset;

/// Band either side of the baseline that counts as touching it, as a fraction
/// of pad height. Small wobbles at the start or end of a stroke fall inside it.
const double baselineBandFraction = 0.03;

/// Where a stroke sits against the baseline (the dashed line, halfway down).
class BaselineFeatures {
  const BaselineFeatures({required this.startSide, required this.crosses});

  /// Side the stroke leaves the baseline on: +1 above, -1 below, and 0 if it
  /// never leaves the band. Only the first part of the stroke decides this.
  final int startSide;

  /// True when the stroke passes clearly through the baseline.
  final bool crosses;
}

/// Works out [BaselineFeatures] for points in pad coordinates. [padHeight] is
/// the height of the pad the points were drawn on, so samples and entries
/// drawn on different sized pads compare the same way. Screen y grows
/// downward, so a point above the baseline has a smaller y.
BaselineFeatures baselineFeatures(
  List<Offset> points,
  double padHeight, {
  double bandFraction = baselineBandFraction,
}) {
  final baselineY = padHeight * 0.5;
  final band = padHeight * bandFraction;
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
