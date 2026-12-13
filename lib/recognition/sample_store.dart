import 'dart:convert';
import 'dart:io';

import 'sample_library.dart';

/// Saves and loads a [SampleLibrary] as a JSON file.
class SampleStore {
  SampleStore(this.file);

  final File file;

  Future<SampleLibrary> load() async {
    if (!await file.exists()) return SampleLibrary();
    final text = await file.readAsString();
    return SampleLibrary.fromJson(jsonDecode(text) as Map<String, dynamic>);
  }

  Future<void> save(SampleLibrary library) async {
    await file.writeAsString(jsonEncode(library.toJson()), flush: true);
  }
}
