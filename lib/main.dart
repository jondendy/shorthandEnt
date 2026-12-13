import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import 'ink/ink_controller.dart';
import 'ink/ink_pad.dart';
import 'recognition/sample_library.dart';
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

  @override
  void initState() {
    super.initState();
    _loadSamples();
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
                child: InkPad(controller: _ink),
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
