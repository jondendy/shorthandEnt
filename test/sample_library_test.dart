import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shorthand_app/recognition/geometry.dart';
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
  final wobbly = [
    for (final p in flat) Offset(p.dx, p.dy + 4 * math.sin(p.dx / 9)),
  ];

  test('an empty library accepts any sample and recognises nothing', () {
    final lib = SampleLibrary();

    expect(lib.check('wk', flat), isA<SafeToSave>());
    expect(lib.recognise(flat), isNull);
  });

  test('a saved sample is recognised under its outline', () {
    final lib = SampleLibrary()..add(outline: 'wk', word: 'week', stroke: flat);

    expect(lib.recognise(flat)?.label, 'wk');
  });

  test('another sample of the same outline is saved without a question', () {
    final lib = SampleLibrary()..add(outline: 'wk', word: 'week', stroke: flat);

    expect(lib.check('wk', slightlyOff), isA<SafeToSave>());
  });

  test('a lookalike under a different outline asks the user', () {
    final lib = SampleLibrary()..add(outline: 'wk', word: 'week', stroke: flat);

    final check = lib.check('wkly', slightlyOff);

    expect(check, isA<LooksLike>());
    expect((check as LooksLike).existingOutline, 'wk');
    expect(check.existingWord, 'week');
  });

  test('a clearly different shape under a new outline is saved without a question', () {
    final lib = SampleLibrary()..add(outline: 'wk', word: 'week', stroke: flat);

    expect(lib.check('o', circle(const Offset(200, 200), 50)), isA<SafeToSave>());
  });

  test('an existing outline keeps its original word', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat)
      ..add(outline: 'wk', word: 'work', stroke: slightlyOff);

    expect(lib.wordFor('wk'), 'week');
    expect(lib.samplesFor('wk'), 2);
  });

  test('an imported sample scores as its raw distance divided by 0.75', () {
    final raw = meanDistance(
      prepare(wobbly, 32),
      prepare(flat, 32),
    );
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat, imported: true);

    final match = lib.recognise(wobbly);

    expect(match, isNotNull);
    expect(match!.distance, closeTo(raw / importedWeight, 1e-9));
  });

  test('removeSample removes one sample and keeps the outline', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat)
      ..add(outline: 'wk', word: 'week', stroke: slightlyOff);

    lib.removeSample('wk', 0);

    expect(lib.samplesFor('wk'), 1);
    expect(lib.wordFor('wk'), 'week');
  });

  test('removing the last sample removes the outline and its word', () {
    final lib = SampleLibrary()..add(outline: 'wk', word: 'week', stroke: flat);

    lib.removeSample('wk', 0);

    expect(lib.outlines, isEmpty);
    expect(lib.wordFor('wk'), isNull);
  });

  test('importJson merges into existing outlines and keeps their word', () {
    final lib = SampleLibrary()..add(outline: 'wk', word: 'week', stroke: flat);
    final incoming = SampleLibrary()
      ..add(outline: 'wk', word: 'work', stroke: slightlyOff, imported: true)
      ..add(outline: 'o', word: 'oh', stroke: circle(Offset.zero, 40), imported: true);

    final added = lib.importJson(incoming.exportJson());

    expect(added, 2);
    expect(lib.outlines, ['o', 'wk']);
    expect(lib.wordFor('wk'), 'week');
    expect(lib.samplesFor('wk'), 2);
    expect(lib.samplesOf('wk')[1].imported, isTrue);
    expect(lib.samplesOf('wk')[0].imported, isFalse);
  });

  test('a bad import changes nothing', () {
    final lib = SampleLibrary()..add(outline: 'wk', word: 'week', stroke: flat);

    expect(() => lib.importJson('not json'), throwsA(anything));
    expect(lib.outlines, ['wk']);
    expect(lib.samplesFor('wk'), 1);
  });

  test('export and import keep the drawn and imported tags', () {
    final lib = SampleLibrary()
      ..add(outline: 'wk', word: 'week', stroke: flat)
      ..add(outline: 'wk', word: 'week', stroke: slightlyOff, imported: true);

    final restored = SampleLibrary.fromJson(lib.toJson());

    expect(restored.samplesOf('wk').map((s) => s.imported), [false, true]);
  });

  test('a first-version file with plain strokes loads as drawn samples', () {
    final json = {
      'wk': {
        'word': 'week',
        'strokes': [
          [
            [0.0, 0.0],
            [100.0, 0.0],
          ],
        ],
      },
    };

    final lib = SampleLibrary.fromJson(json);

    expect(lib.samplesOf('wk').single.imported, isFalse);
    expect(lib.recognise(flat)?.label, 'wk');
  });
}
