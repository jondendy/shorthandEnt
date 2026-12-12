import 'dart:ui' show Offset;

import 'package:flutter/foundation.dart';

import 'ink_stroke.dart';

/// Records pen input as strokes.
///
/// Only the first pointer (finger or stylus) that goes down draws; other
/// pointers are ignored until it lifts. This stops a second touch from
/// corrupting the stroke in progress.
class InkController extends ChangeNotifier {
  final List<InkStroke> _strokes = [];
  InkStroke? _active;
  int? _activePointer;

  /// Completed strokes, oldest first.
  List<InkStroke> get strokes => List.unmodifiable(_strokes);

  /// The stroke currently being drawn, or null when the pen is up.
  InkStroke? get activeStroke => _active;

  void pointerDown(int pointer, Offset position) {
    if (_activePointer != null) return;
    _activePointer = pointer;
    _active = InkStroke()..add(_sample(position));
    notifyListeners();
  }

  void pointerMove(int pointer, Offset position) {
    if (pointer != _activePointer) return;
    _active!.add(_sample(position));
    notifyListeners();
  }

  void pointerUp(int pointer) {
    if (pointer != _activePointer) return;
    _strokes.add(_active!);
    _active = null;
    _activePointer = null;
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    _active = null;
    _activePointer = null;
    notifyListeners();
  }

  InkPoint _sample(Offset position) =>
      InkPoint(position, DateTime.now().millisecondsSinceEpoch);
}
