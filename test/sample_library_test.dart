import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shorthand_app/recognition/sample_library.dart';

List<Offset> line(Offset from, Offset to, {int points = 10}) => [
      for (var i = 0; i < points; i++)
        Offset(
          from.dx + (to.dx - from.dx) * i / (points - 1),
          from.dy + (to.dy - from.dy) * i / (points - 1),
        ),
    ];

List<Offset> circle(Offset centre, double radius, {int points = 48}) => [
      for (var i = 0; i <= points; i++)
        Offset(
          centre.dx + radius * math.cos(2 * math.pi * i / points),
          centre.dy + radius * math.sin(2 * math.pi * i / points),
        ),
    ];

void main() {
  final flat = line(Offset.zero, const Offset(100, 0));
  final slightlyOff = line(const Offset(0, 3), const Offset(100, 3));

  test('an empty library accepts any sample and recognises nothing', () {
    final lib = SampleLibrary();

    expect(lib.check('wk', flat), isA<SafeToSave>());
    expect(lib.recognise(flat), isNull);
  });

  test('a saved sample is recognised under its outline', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat);

    expect(lib.recognise(flat)?.label, 'wk');
  });

  test('another sample of the same outline is saved without a question', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat);

    expect(lib.check('wk', slightlyOff), isA<SafeToSave>());
  });

  test('a lookalike under a different outline asks the user', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat);

    final check = lib.check('wkly', slightlyOff);

    expect(check, isA<LooksLike>());
    expect((check as LooksLike).existingOutline, 'wk');
    expect(check.existingWord, 'week');
  });

  test('a clearly different shape under a new outline is saved without a question', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat);

    expect(
      lib.check('o', circle(const Offset(200, 200), 50)),
      isA<SafeToSave>(),
    );
  });

  test('an existing outline keeps its original word', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat)
      ..add(outline: 'wk', word: 'work', stroke: slightlyOff);

    expect(lib.wordFor('wk'), 'week');
    expect(lib.samplesFor('wk'), 2);
  });

  test('recognition still works after a JSON round-trip', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat)
      ..add(outline: 'o', word: 'oh', stroke: circle(Offset.zero, 40));

    final restored = SampleLibrary.fromJson(lib.toJson());

    expect(restored.outlines, ['o', 'wk']);
    expect(restored.wordFor('wk'), 'week');
    expect(restored.recognise(flat)?.label, 'wk');
  });

  test('removeOutline deletes the outline and its samples', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat)
      ..add(outline: 'o', word: 'oh', stroke: circle(Offset.zero, 40));

    lib.removeOutline('wk');

    expect(lib.outlines, ['o']);
    expect(lib.recognise(flat), isNull);
  });
}
