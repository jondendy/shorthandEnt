import 'dart:ui' show Offset;

import 'package:flutter/material.dart';

import '../ink/ink_controller.dart';
import '../ink/ink_pad.dart';
import '../recognition/sample_library.dart';
import '../recognition/sample_store.dart';

const _newOutline = '__new__';

class SampleScreen extends StatefulWidget {
  const SampleScreen({super.key, required this.library, required this.store});

  final SampleLibrary library;
  final SampleStore store;

  @override
  State<SampleScreen> createState() => _SampleScreenState();
}

class _SampleScreenState extends State<SampleScreen> {
  final _ink = InkController();
  final _outlineText = TextEditingController();
  final _wordText = TextEditingController();
  late String _choice;
  String _message = '';

  @override
  void initState() {
    super.initState();
    final outlines = widget.library.outlines;
    _choice = outlines.isEmpty ? _newOutline : outlines.first;
  }

  @override
  void dispose() {
    _ink.dispose();
    _outlineText.dispose();
    _wordText.dispose();
    super.dispose();
  }

  /// The drawn outline as one point list. Teeline outlines are normally a
  /// single joined stroke, so multiple strokes are joined in drawing order.
  List<Offset> _points() => [
        for (final s in _ink.strokes)
          for (final p in s.points) p.position,
      ];

  Future<void> _save() async {
    final points = _points();
    if (points.isEmpty) {
      _say('Draw the outline first.');
      return;
    }

    late final String outline;
    late final String word;
    if (_choice == _newOutline) {
      outline = _outlineText.text.trim();
      word = _wordText.text.trim();
      if (outline.isEmpty || word.isEmpty) {
        _say('Enter both the outline name and its word.');
        return;
      }
      if (widget.library.outlines.contains(outline)) {
        _say('"$outline" already exists. Pick it from the list instead.');
        return;
      }
    } else {
      outline = _choice;
      word = widget.library.wordFor(outline)!;
    }

    var target = outline;
    var targetWord = word;
    final check = widget.library.check(outline, points);
    if (check is LooksLike) {
      final different = await _askDifferentWords(
        outline,
        check.existingOutline,
        check.existingWord,
      );
      if (different == null) return; // cancelled, keep the drawing
      if (!different) {
        target = check.existingOutline;
        targetWord = check.existingWord;
      }
    }

    widget.library.add(outline: target, word: targetWord, stroke: points);
    await widget.store.save(widget.library);
    _ink.clear();
    setState(() {
      _choice = target;
      _outlineText.clear();
      _wordText.clear();
      _message =
          'Saved "$target" ($targetWord). ${widget.library.samplesFor(target)} sample(s).';
    });
  }

  /// Returns true for "different words", false for "same word", or null if
  /// the user cancelled.
  Future<bool?> _askDifferentWords(
    String newOutline,
    String existing,
    String existingWord,
  ) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Looks similar'),
        content: Text(
          'This shape is close to "$existing" ($existingWord). '
          'Are "$newOutline" and "$existing" meant to be different words?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: Text('No, save as "$existing"'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes, different'),
          ),
        ],
      ),
    );
  }

  void _say(String text) => setState(() => _message = text);

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    final isNew = _choice == _newOutline;
    final outline = Theme.of(context).colorScheme.outline;

    return Scaffold(
      appBar: AppBar(title: const Text('Sample collection')),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 0),
            child: Row(
              children: [
                Expanded(
                  child: DropdownButton<String>(
                    isExpanded: true,
                    value: _choice,
                    items: [
                      for (final o in library.outlines)
                        DropdownMenuItem(
                          value: o,
                          child: Text('$o (${library.wordFor(o)})'),
                        ),
                      const DropdownMenuItem(
                        value: _newOutline,
                        child: Text('+ New outline'),
                      ),
                    ],
                    onChanged: (v) => setState(() => _choice = v!),
                  ),
                ),
              ],
            ),
          ),
          if (isNew)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _outlineText,
                      decoration: const InputDecoration(
                        labelText: 'Outline',
                        isDense: true,
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextField(
                      controller: _wordText,
                      decoration: const InputDecoration(
                        labelText: 'Word',
                        isDense: true,
                      ),
                    ),
                  ),
                ],
              ),
            ),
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
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
            child: Row(
              children: [
                OutlinedButton(
                  onPressed: _ink.clear,
                  child: const Text('Clear'),
                ),
                const Spacer(),
                FilledButton(
                  onPressed: _save,
                  child: const Text('Save sample'),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(_message),
          ),
        ],
      ),
    );
  }
}
