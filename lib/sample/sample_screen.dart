import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset;
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../ink/ink_controller.dart';
import '../ink/ink_pad.dart';
import '../recognition/sample_library.dart';
import '../recognition/sample_store.dart';
import 'sample_thumb.dart';

const _newOutline = '__new__';

class SampleScreen extends StatefulWidget {
  const SampleScreen({super.key, required this.library, required this.store});

  final SampleLibrary library;
  final SampleStore store;

  @override
  State<SampleScreen> createState() => _SampleScreenState();
}

class _SampleScreenState extends State<SampleScreen> {
  /// Height of the drawing pad, saved with each sample so baseline positions
  /// can be compared with the entry pad.
  double _padHeight = 0;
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

  void _say(String text) {
    if (mounted) setState(() => _message = text);
  }

  /// Writes the library to disk. Returns false and shows the error if it fails.
  Future<bool> _persist() async {
    try {
      await widget.store.save(widget.library);
      return true;
    } catch (e) {
      _say('Could not save to ${widget.store.file.path}: $e');
      return false;
    }
  }

  /// The drawn outline as one point list, joining strokes in drawing order.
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
      if (!mounted || different == null) return; // cancelled
      if (!different) {
        target = check.existingOutline;
        targetWord = check.existingWord;
      }
    }

    widget.library.add(
      outline: target,
      word: targetWord,
      stroke: points,
      padHeight: _padHeight > 0 ? _padHeight : null,
    );
    setState(() {
      _choice = target;
      _outlineText.clear();
      _wordText.clear();
      _ink.clear();
      _message =
          'Saved "$target" ($targetWord), ${widget.library.samplesFor(target)} sample(s).';
    });
    await _persist();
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

  Future<bool> _confirm(String title, String text, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: Text(text),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(action),
          ),
        ],
      ),
    );
    return ok == true;
  }

  void _resetChoiceIfGone() {
    if (_choice != _newOutline && !widget.library.outlines.contains(_choice)) {
      final outlines = widget.library.outlines;
      _choice = outlines.isEmpty ? _newOutline : outlines.first;
    }
  }

  Future<void> _deleteOutline(String outline) async {
    final ok = await _confirm(
      'Delete outline?',
      'Delete "$outline" (${widget.library.wordFor(outline)}) and all '
          '${widget.library.samplesFor(outline)} of its samples?',
      'Delete',
    );
    if (!ok) return;
    widget.library.removeOutline(outline);
    setState(() {
      _resetChoiceIfGone();
      _message = 'Deleted "$outline".';
    });
    await _persist();
  }

  Future<void> _deleteSample(String outline, int index) async {
    final isLast = widget.library.samplesFor(outline) == 1;
    if (isLast) {
      final ok = await _confirm(
        'Delete last sample?',
        'This is the only sample for "$outline". Deleting it removes the '
            'outline and its word too.',
        'Delete',
      );
      if (!ok) return;
    }
    widget.library.removeSample(outline, index);
    setState(() {
      _resetChoiceIfGone();
      _message = isLast
          ? 'Deleted "$outline".'
          : 'Deleted sample ${index + 1} of "$outline".';
    });
    await _persist();
  }

  Future<void> _export() async {
    final bytes = Uint8List.fromList(utf8.encode(widget.library.exportJson()));
    final uri = await FilePicker.saveFile(
      dialogTitle: 'Export samples',
      fileName: 'shorthand-samples.json',
      mimeType: 'application/json',
      bytes: bytes,
    );
    _say(uri == null
        ? 'Export cancelled.'
        : 'Exported ${widget.library.outlines.length} outline(s).');
  }

  Future<void> _import() async {
    final List<PlatformFile> picked;
    try {
      picked = await FilePicker.pickFiles(
        dialogTitle: 'Import samples',
        type: FileType.custom,
        allowedExtensions: const ['json'],
      );
    } catch (e) {
      _say('Could not open the file picker: $e');
      return;
    }
    if (picked.isEmpty) return; // cancelled

    final String text;
    try {
      final path = picked.single.path;
      if (path == null) {
        _say('Could not read the file: the picker gave no file path.');
        return;
      }
      text = await File(path).readAsString();
    } catch (e) {
      _say('Could not read the file: $e');
      return;
    }

    final int added;
    try {
      added = widget.library.importJson(text);
    } catch (e) {
      _say('Import failed, nothing changed: $e');
      return;
    }
    setState(() {
      _resetChoiceIfGone();
      _message = 'Imported $added sample(s). Imported samples count at 75%.';
    });
    await _persist();
  }

  Widget _outlineList() {
    final library = widget.library;
    final outlines = library.outlines;
    if (outlines.isEmpty) {
      return const Center(child: Text('No outlines saved yet.'));
    }
    return ListView(
      children: [
        for (final o in outlines)
          ExpansionTile(
            title: Text('$o  →  ${library.wordFor(o)}'),
            subtitle: Text(
              '${library.samplesFor(o)} sample(s)',
            ),
            trailing: IconButton(
              tooltip: 'Delete outline',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteOutline(o),
            ),
            childrenPadding: const EdgeInsets.all(8),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final (i, s) in library.samplesOf(o).indexed)
                    SampleThumb(
                      points: s.points,
                      imported: s.imported,
                      number: i + 1,
                      onDelete: () => _deleteSample(o, i),
                    ),
                ],
              ),
            ],
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final library = widget.library;
    final isNew = _choice == _newOutline;
    final outlineColor = Theme.of(context).colorScheme.outline;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Sample collection'),
        actions: [
          IconButton(
            tooltip: 'Import samples',
            icon: const Icon(Icons.file_download_outlined),
            onPressed: _import,
          ),
          IconButton(
            tooltip: 'Export samples',
            icon: const Icon(Icons.file_upload_outlined),
            onPressed: _export,
          ),
        ],
      ),
      body: Column(
        children: [
          // Top third or so: saved outlines and their samples.
          Expanded(
            flex: 2,
            child: Container(
              margin: const EdgeInsets.fromLTRB(12, 12, 12, 0),
              decoration: BoxDecoration(
                border: Border.all(color: outlineColor),
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: _outlineList(),
              ),
            ),
          ),
          // Entry controls and pad take at least a third of the screen.
          Expanded(
            flex: 3,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Column(
                children: [
                  DropdownButton<String>(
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
                  if (isNew) ...[
                    TextField(
                      controller: _outlineText,
                      decoration: const InputDecoration(
                        labelText: 'Outline',
                        isDense: true,
                      ),
                    ),
                    const SizedBox(height: 6),
                    TextField(
                      controller: _wordText,
                      decoration: const InputDecoration(
                        labelText: 'Word',
                        isDense: true,
                      ),
                    ),
                  ],
                  const SizedBox(height: 8),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        border: Border.all(color: outlineColor),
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
                  Row(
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
                  const SizedBox(height: 4),
                  Text(
                    _message,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                  Text(
                    'File: ${widget.store.file.path}',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.labelSmall,
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
