import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shorthand_app/ink/ink_controller.dart';

void main() {
  test('one pointer makes one stroke with its points in order', () {
    final ink = InkController();

    ink.pointerDown(1, const Offset(0, 0));
    ink.pointerMove(1, const Offset(5, 5));
    ink.pointerMove(1, const Offset(10, 10));
    ink.pointerUp(1);

    expect(ink.strokes, hasLength(1));
    expect(ink.strokes.single.points, hasLength(3));
    expect(ink.strokes.single.points.last.position, const Offset(10, 10));
    expect(ink.activeStroke, isNull);
  });

  test('a second pointer is ignored while the first is drawing', () {
    final ink = InkController();

    ink.pointerDown(1, const Offset(0, 0));
    ink.pointerDown(2, const Offset(50, 50));
    ink.pointerMove(2, const Offset(60, 60));
    ink.pointerUp(2);

    expect(ink.strokes, isEmpty);
    expect(ink.activeStroke!.points, hasLength(1));

    ink.pointerUp(1);

    expect(ink.strokes, hasLength(1));
    expect(ink.strokes.single.points, hasLength(1));
  });

  test('a tap is kept as a single-point stroke', () {
    final ink = InkController();

    ink.pointerDown(1, const Offset(20, 20));
    ink.pointerUp(1);

    expect(ink.strokes, hasLength(1));
    expect(ink.strokes.single.points, hasLength(1));
  });

  test('clear removes all strokes and any stroke in progress', () {
    final ink = InkController();

    ink.pointerDown(1, const Offset(0, 0));
    ink.pointerUp(1);
    ink.pointerDown(2, const Offset(0, 0));
    ink.clear();

    expect(ink.strokes, isEmpty);
    expect(ink.activeStroke, isNull);
  });
}
