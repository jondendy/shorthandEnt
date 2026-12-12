import 'package:flutter/material.dart';

import 'ink/ink_controller.dart';
import 'ink/ink_pad.dart';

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

  @override
  void dispose() {
    _ink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Shorthand'),
        actions: [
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
        ],
      ),
    );
  }
}
