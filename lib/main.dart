import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'ink/ink_controller.dart';
import 'ink/ink_pad.dart';
import 'recognition/sample_library.dart';
import 'recognition/template_matcher.dart';
import 'recognition/sample_store.dart';
import 'sample/sample_screen.dart';

void main() => runApp(const ShorthandApp());

class ShorthandApp extends StatelessWidget {
  const ShorthandApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Shorthand',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: const CapturePage(),
    );
  }
}

class CapturePage extends StatefulWidget {
  const CapturePage({super.key});

  @override
  State<CapturePage> createState() => _CapturePageState();
}

class _CapturePageState extends State<CapturePage> {
  final _ink = InkController();
  SampleLibrary? _library;
  SampleStore? _store;
  String? _loadError;

  /// Strokes already handled, so each pen-up is recognised once.
  int _seenStrokes = 0;
  double _padHeight = 0;
  List<ShapeMatch> _candidates = const [];
  String? _output;

  /// The dashed baseline on the pad: halfway down, as on the sample screen.
  double get _baselineY => _padHeight * 0.5;

  @override
  void initState() {
    super.initState();
    _ink.addListener(_onInk);
    _loadSamples();
  }

  /// The stroke list grows only on pen-up, so this recognises each stroke
  /// once and ignores pointer moves.
  void _onInk() {
    final strokes = _ink.strokes;
    if (strokes.isEmpty) {
      _seenStrokes = 0;
      if (_candidates.isNotEmpty || _output != null) {
        setState(() {
          _candidates = const [];
          _output = null;
        });
      }
      return;
    }
    if (strokes.length == _seenStrokes) return;
    _seenStrokes = strokes.length;

    final library = _library;
    final last = [for (final p in strokes.last.points) p.position];
    final found = library == null || library.outlines.isEmpty
        ? const <ShapeMatch>[]
        : library.candidates(last, baselineY: _baselineY, count: 3);
    setState(() => _candidates = found);
  }

  /// If loading fails, the library stays null so the screen never saves an
  /// empty library over the existing file.
  Future<void> _loadSamples() async {
    try {
      final dir = await getApplicationDocumentsDirectory();
      final store = SampleStore(File('${dir.path}/samples.json'));
      final library = await store.load();
      if (mounted) {
        setState(() {
          _store = store;
          _library = library;
        });
      }
    } catch (e) {
      if (mounted) setState(() => _loadError = 'Could not load samples: $e');
    }
  }

  @override
  void dispose() {
    _ink.removeListener(_onInk);
    _ink.dispose();
    super.dispose();
  }

  void _openSamples() {
    final library = _library;
    final store = _store;
    if (library == null || store == null) return;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => SampleScreen(library: library, store: store),
      ),
    );
  }

  /// The likeliest matches as tappable choices. Tapping one shows its word.
  Widget _candidateRow() {
    final library = _library;
    if (_candidates.isEmpty || library == null) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 8,
        children: [
          for (final c in _candidates)
            ActionChip(
              label: Text(library.wordFor(c.label) ?? c.label),
              onPressed: () => setState(() {
                _output = library.wordFor(c.label) ?? c.label;
              }),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shorthand'),
        actions: [
          IconButton(
            tooltip: 'Sample collection',
            icon: const Icon(Icons.school_outlined),
            onPressed: _openSamples,
          ),
          IconButton(
            tooltip: 'Clear',
            icon: const Icon(Icons.delete_outline),
            onPressed: _ink.clear,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: Container(
              margin: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                border: Border.all(color: outline),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    _padHeight = constraints.maxHeight;
                    return InkPad(controller: _ink, guides: const [0.5]);
                  },
                ),
              ),
            ),
          ),
          ListenableBuilder(
            listenable: _ink,
            builder: (context, _) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text('Strokes captured: ${_ink.strokes.length}'),
            ),
          ),
          _candidateRow(),
          if (_output != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                _output!,
                style: Theme.of(context).textTheme.headlineSmall,
              ),
            ),
          if (_loadError != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(_loadError!, textAlign: TextAlign.center),
            ),
        ],
      ),
    );
  }
}
