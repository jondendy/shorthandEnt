import 'dart:ui' show Offset;

import 'geometry.dart';
import 'template_matcher.dart';

/// Outcome of checking a new sample before it is saved.
sealed class SaveCheck {
  const SaveCheck();
}

/// Nothing similar is stored under a different outline, so save as chosen.
class SafeToSave extends SaveCheck {
  const SafeToSave();
}

/// The shape is close to an existing outline with a different name. Ask the
/// user whether the two are meant to be different words.
class LooksLike extends SaveCheck {
  const LooksLike(this.existingOutline, this.existingWord);

  final String existingOutline;
  final String existingWord;
}

/// Labelled outline samples. Each outline (the shorthand shape) has one
/// longhand [word] and one or more drawn samples.
class SampleLibrary {
  SampleLibrary({
    this.samples = 32,
    this.matchThreshold = 0.25,
    this.similarThreshold = 0.35,
  });

  /// Points each stroke is resampled to before comparison.
  final int samples;

  /// Distance within which [recognise] returns a match.
  final double matchThreshold;

  /// Distance within which a new sample counts as looking like an existing one.
  final double similarThreshold;

  final Map<String, _Entry> _entries = {};

  List<String> get outlines => _entries.keys.toList()..sort();

  String? wordFor(String outline) => _entries[outline]?.word;

  int samplesFor(String outline) => _entries[outline]?.strokes.length ?? 0;

  /// Removes an outline and all its samples.
  void removeOutline(String outline) => _entries.remove(outline);

  /// Checks a sample about to be saved under [outline]. Returns [LooksLike]
  /// when it is close to a different outline's samples.
  SaveCheck check(String outline, List<Offset> stroke) {
    final near = _nearest(stroke);
    if (near == null || near.outline == outline) return const SafeToSave();
    if (near.distance > similarThreshold) return const SafeToSave();
    return LooksLike(near.outline, _entries[near.outline]!.word);
  }

  /// Adds a sample. If [outline] already exists, its stored word is kept and
  /// [word] is ignored, so one outline always means one word.
  void add({
    required String outline,
    required String word,
    required List<Offset> stroke,
  }) {
    final entry = _entries.putIfAbsent(outline, () => _Entry(word));
    entry.strokes.add(stroke);
  }

  /// Returns the closest outline, or null if nothing is within
  /// [matchThreshold].
  ShapeMatch? recognise(List<Offset> stroke) {
    final near = _nearest(stroke);
    if (near == null || near.distance > matchThreshold) return null;
    return ShapeMatch(near.outline, near.distance);
  }

  Map<String, dynamic> toJson() => {
        for (final e in _entries.entries)
          e.key: {
            'word': e.value.word,
            'strokes': [
              for (final s in e.value.strokes)
                [
                  for (final p in s) [p.dx, p.dy],
                ],
            ],
          },
      };

  factory SampleLibrary.fromJson(Map<String, dynamic> json) {
    final library = SampleLibrary();
    json.forEach((outline, value) {
      final map = value as Map<String, dynamic>;
      final word = map['word'] as String;
      for (final s in map['strokes'] as List) {
        final stroke = [
          for (final p in s as List)
            Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
        ];
        library.add(outline: outline, word: word, stroke: stroke);
      }
    });
    return library;
  }

  ({String outline, double distance})? _nearest(List<Offset> stroke) {
    if (_entries.isEmpty) return null;
    final probe = prepare(stroke, samples);
    ({String outline, double distance})? best;
    for (final e in _entries.entries) {
      for (final s in e.value.strokes) {
        final d = meanDistance(probe, prepare(s, samples));
        if (best == null || d < best.distance) {
          best = (outline: e.key, distance: d);
        }
      }
    }
    return best;
  }
}

class _Entry {
  _Entry(this.word);

  final String word;
  final List<List<Offset>> strokes = [];
}
