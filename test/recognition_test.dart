import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:flutter_test/flutter_test.dart';
import 'package:shorthand_app/recognition/geometry.dart';
import 'package:shorthand_app/recognition/template_matcher.dart';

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

List<Offset> zigzag({int peaks = 4}) => [
      for (var i = 0; i <= peaks * 2; i++)
        Offset(i * 20.0, i.isEven ? 0 : 60),
    ];

void main() {
  group('resample', () {
    test('returns exactly the requested number of points', () {
      expect(resample(line(Offset.zero, const Offset(100, 0)), 32), hasLength(32));
    });

    test('keeps the first and last points', () {
      final out = resample(line(Offset.zero, const Offset(100, 0)), 16);
      expect(out.first, Offset.zero);
      expect(out.last.dx, closeTo(100, 1e-6));
    });

    test('spaces points evenly along the path', () {
      final out = resample(line(Offset.zero, const Offset(90, 0)), 10);
      for (var i = 1; i < out.length; i++) {
        expect(out[i].dx - out[i - 1].dx, closeTo(10, 1e-6));
      }
    });

    test('a single tap becomes repeated points at that position', () {
      final out = resample(const [Offset(5, 5)], 8);
      expect(out, everyElement(const Offset(5, 5)));
    });
  });

  group('normalise', () {
    test('a stroke and its scaled, moved copy normalise to the same shape', () {
      final a = normalise(resample(line(Offset.zero, const Offset(100, 0)), 16));
      final b = normalise(resample(
        line(const Offset(300, 40), const Offset(350, 40)),
        16,
      ));
      for (var i = 0; i < a.length; i++) {
        expect(a[i].dx, closeTo(b[i].dx, 1e-6));
        expect(a[i].dy, closeTo(b[i].dy, 1e-6));
      }
    });
  });

  group('TemplateMatcher', () {
    test('returns null when there are no templates', () {
      expect(TemplateMatcher().match(line(Offset.zero, const Offset(50, 0))), isNull);
    });

    test('a stroke matches its own template with near-zero distance', () {
      final m = TemplateMatcher()
        ..addTemplate('line', line(Offset.zero, const Offset(100, 0)));

      final result = m.match(line(Offset.zero, const Offset(100, 0)));

      expect(result, isNotNull);
      expect(result!.label, 'line');
      expect(result.distance, lessThan(1e-6));
    });

    test('matches a bigger, moved copy of the same shape', () {
      final m = TemplateMatcher()
        ..addTemplate('line', line(Offset.zero, const Offset(100, 0)));

      final result = m.match(line(const Offset(400, 300), const Offset(480, 300)));

      expect(result?.label, 'line');
    });

    test('still matches a slightly wobbly version of the template', () {
      final m = TemplateMatcher()
        ..addTemplate('line', line(Offset.zero, const Offset(100, 0)));
      final wobbly = [
        for (final p in line(Offset.zero, const Offset(100, 0)))
          Offset(p.dx, p.dy + 2 * math.sin(p.dx / 7)),
      ];

      expect(m.match(wobbly)?.label, 'line');
    });

    test('rejects a clearly different shape', () {
      final m = TemplateMatcher()
        ..addTemplate('line', line(Offset.zero, const Offset(100, 0)));

      expect(m.match(circle(const Offset(200, 200), 50)), isNull);
    });

    test('direction matters: a leftward stroke does not match a rightward one', () {
      final m = TemplateMatcher()
        ..addTemplate('right', line(Offset.zero, const Offset(100, 0)));

      expect(m.match(line(const Offset(100, 0), Offset.zero)), isNull);
    });

    test('picks the closest of several templates', () {
      final m = TemplateMatcher()
        ..addTemplate('line', line(Offset.zero, const Offset(100, 0)))
        ..addTemplate('zigzag', zigzag());

      expect(m.match(line(Offset.zero, const Offset(60, 0)))?.label, 'line');
      expect(m.match(zigzag(peaks: 4))?.label, 'zigzag');
    });

    test('clear removes all templates', () {
      final m = TemplateMatcher()
        ..addTemplate('line', line(Offset.zero, const Offset(100, 0)));
      m.clear();

      expect(m.templateCount, 0);
      expect(m.match(line(Offset.zero, const Offset(100, 0))), isNull);
    });
  });
}
