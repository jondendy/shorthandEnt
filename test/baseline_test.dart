import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shorthand_app/recognition/baseline.dart';

void main() {
  // Baseline at y = 100. Smaller y is above.
  test('stroke starting below and rising above has startSide -1 and crosses', () {
    final f = baselineFeatures(
      [const Offset(0, 120), const Offset(10, 100), const Offset(20, 60)],
      100,
    );
    expect(f.startSide, -1);
    expect(f.crosses, isTrue);
  });

  test('stroke starting on the line and rising has startSide +1, no crossing', () {
    final f = baselineFeatures(
      [const Offset(0, 100), const Offset(10, 80), const Offset(20, 60)],
      100,
    );
    expect(f.startSide, 1);
    expect(f.crosses, isFalse);
  });

  test('wobble inside the band does not set a side', () {
    final f = baselineFeatures(
      [const Offset(0, 102), const Offset(10, 98), const Offset(20, 101)],
      100,
    );
    expect(f.startSide, 0);
    expect(f.crosses, isFalse);
  });
}
