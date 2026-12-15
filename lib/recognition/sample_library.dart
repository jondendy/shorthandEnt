import 'dart:convert';
import 'dart:ui' show Offset;

import 'baseline.dart';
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

/// Added to the score when the start side of a stroke differs from the sample.
/// Shape distances are in the same units, so this is a tuning constant.
const double sideMismatchPenalty = 0.15;

/// Added to the score when one passes through the baseline and the other
/// does not.
const double crossMismatchPenalty = 0.10;

/// Weight of an imported sample. Drawn samples count at 1.0, so an imported
/// sample must be about 25% closer than a drawn one to win.
const double importedWeight = 0.75;

/// One stored outline sample, drawn by the user or imported.
class Sample {
  const Sample(this.points, {this.imported = false, this.padHeight});

  final List<Offset> points;
  final bool imported;

  /// Height of the pad this sample was drawn on. Null for samples saved before
  /// this was recorded; those are compared on shape only.
  final double? padHeight;

  double get weight => imported ? importedWeight : 1.0;
}

/// Labelled outline samples. Each outline (the shorthand shape) has one
/// longhand word and one or more samples.
class SampleLibrary {
  SampleLibrary({
    this.samples = 32,
    this.matchThreshold = 0.25,
    this.similarThreshold = 0.35,
  });

  /// Points each stroke is resampled to before comparison.
  final int samples;

  /// Weighted distance within which [recognise] returns a match.
  final double matchThreshold;

  /// Weighted distance within which a new sample counts as looking like an
  /// existing one.
  final double similarThreshold;

  final Map<String, _Entry> _entries = {};

  List<String> get outlines => _entries.keys.toList()..sort();

  String? wordFor(String outline) => _entries[outline]?.word;

  int samplesFor(String outline) => _entries[outline]?.samples.length ?? 0;

  List<Sample> samplesOf(String outline) =>
      List.unmodifiable(_entries[outline]?.samples ?? const <Sample>[]);

  /// Checks a sample about to be saved under [outline]. Returns [LooksLike]
  /// when it is close to a different outline's samples.
  SaveCheck check(String outline, List<Offset> stroke) {
    final near = _nearest(stroke, null);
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
    bool imported = false,
    double? padHeight,
  }) {
    final entry = _entries.putIfAbsent(outline, () => _Entry(word));
    entry.samples.add(Sample(stroke, imported: imported, padHeight: padHeight));
  }

  /// Removes one sample. An outline with no samples left is removed with its
  /// word, because a word with no shape can never be matched.
  void removeSample(String outline, int index) {
    final entry = _entries[outline];
    if (entry == null) return;
    entry.samples.removeAt(index);
    if (entry.samples.isEmpty) _entries.remove(outline);
  }

  void removeOutline(String outline) => _entries.remove(outline);

  /// Returns the closest outline, or null if nothing is within
  /// [matchThreshold]. Pass [padHeight] to include baseline side and crossing.
  ShapeMatch? recognise(List<Offset> stroke, {double? padHeight}) {
    final near = _nearest(stroke, padHeight);
    if (near == null || near.distance > matchThreshold) return null;
    return ShapeMatch(near.outline, near.distance);
  }

  /// The best score for each outline, closest first, at most [count] long.
  /// Unlike [recognise] this has no threshold, so the caller can always show
  /// the likeliest choices.
  List<ShapeMatch> candidates(
    List<Offset> stroke, {
    double? padHeight,
    int count = 3,
  }) {
    final best = <String, double>{};
    for (final hit in _scores(stroke, padHeight)) {
      final current = best[hit.outline];
      if (current == null || hit.score < current) {
        best[hit.outline] = hit.score;
      }
    }
    final ranked = [
      for (final e in best.entries) ShapeMatch(e.key, e.value),
    ]..sort((a, b) => a.distance.compareTo(b.distance));
    return ranked.take(count).toList();
  }

  /// Merges a library from JSON text into this one. Existing outlines keep
  /// their word. Samples keep their own source tag. Returns the number of
  /// samples added. Nothing changes if the text cannot be parsed.
  int importJson(String text) {
    final incoming = SampleLibrary.fromJson(
      jsonDecode(text) as Map<String, dynamic>,
    );
    var added = 0;
    for (final outline in incoming.outlines) {
      final word = incoming.wordFor(outline)!;
      for (final s in incoming.samplesOf(outline)) {
        add(
          outline: outline,
          word: word,
          stroke: s.points,
          imported: s.imported,
          padHeight: s.padHeight,
        );
        added++;
      }
    }
    return added;
  }

  String exportJson() => jsonEncode(toJson());

  Map<String, dynamic> toJson() => {
        for (final e in _entries.entries)
          e.key: {
            'word': e.value.word,
            'samples': [
              for (final s in e.value.samples)
                {
                  'source': s.imported ? 'imported' : 'drawn',
                  if (s.padHeight != null) 'padHeight': s.padHeight,
                  'points': [
                    for (final p in s.points) [p.dx, p.dy],
                  ],
                },
            ],
          },
      };

  factory SampleLibrary.fromJson(Map<String, dynamic> json) {
    final library = SampleLibrary();
    json.forEach((outline, value) {
      final map = value as Map<String, dynamic>;
      final word = map['word'] as String;
      if (map['samples'] is List) {
        for (final item in map['samples'] as List) {
          final m = item as Map<String, dynamic>;
          library.add(
            outline: outline,
            word: word,
            stroke: _pointsFrom(m['points'] as List),
            imported: m['source'] == 'imported',
            padHeight: (m['padHeight'] as num?)?.toDouble(),
          );
        }
      } else {
        // Files from the first version stored plain strokes, all drawn.
        for (final s in map['strokes'] as List) {
          library.add(
            outline: outline,
            word: word,
            stroke: _pointsFrom(s as List),
          );
        }
      }
    });
    return library;
  }

  /// Every sample's score against [stroke]: weighted shape distance, plus
  /// baseline penalties when [padHeight] is given. A sample without a recorded
  /// pad height gets shape distance only.
  Iterable<({String outline, double score})> _scores(
    List<Offset> stroke,
    double? padHeight,
  ) sync* {
    if (_entries.isEmpty) return;
    final probe = prepare(stroke, samples);
    final probeFeatures =
        padHeight == null ? null : baselineFeatures(stroke, padHeight);
    for (final e in _entries.entries) {
      for (final s in e.value.samples) {
        var score = meanDistance(probe, prepare(s.points, samples)) / s.weight;
        if (probeFeatures != null && s.padHeight != null) {
          score += _penalty(
            probeFeatures,
            baselineFeatures(s.points, s.padHeight!),
          );
        }
        yield (outline: e.key, score: score);
      }
    }
  }

  /// Closest sample by weighted score, or null if there are none.
  ({String outline, double distance})? _nearest(
    List<Offset> stroke,
    double? padHeight,
  ) {
    ({String outline, double distance})? best;
    for (final hit in _scores(stroke, padHeight)) {
      if (best == null || hit.score < best.distance) {
        best = (outline: hit.outline, distance: hit.score);
      }
    }
    return best;
  }

  double _penalty(BaselineFeatures a, BaselineFeatures b) {
    var total = 0.0;
    // A stroke that never leaves the band has no side, so it is not penalised.
    if (a.startSide != 0 && b.startSide != 0 && a.startSide != b.startSide) {
      total += sideMismatchPenalty;
    }
    if (a.crosses != b.crosses) total += crossMismatchPenalty;
    return total;
  }
}

List<Offset> _pointsFrom(List raw) => [
      for (final p in raw)
        Offset((p[0] as num).toDouble(), (p[1] as num).toDouble()),
    ];

class _Entry {
  _Entry(this.word);

  final String word;
  final List<Sample> samples = [];
}
