import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

/// Offline-first local storage.
///
/// Small documents (settings, library index, notebook, habit data) are loaded
/// into memory once at startup so reads are synchronous; writes are atomic
/// (write temp file, then rename) and serialised per document. Large blobs
/// (parsed books, segment maps) are read on demand.
///
/// Kept behind this small interface so it can be swapped for SQLite (Drift)
/// when cloud sync lands (IMPLEMENTATION_PLAN.md Phase 7).
class JsonStore {
  JsonStore._(this.root, this._docs);

  final Directory root;
  final Map<String, Object?> _docs;
  final Map<String, Future<void>> _pending = {};

  static Future<JsonStore> open(Directory root) async {
    await root.create(recursive: true);
    await Directory('${root.path}/books').create(recursive: true);
    final docs = <String, Object?>{};
    // Every document saved with [saveDoc] (`<name>.json`; half-written
    // `.json.tmp` files are ignored), so a new one can't be forgotten.
    await for (final entry in root.list()) {
      if (entry is! File || !entry.path.endsWith('.json')) continue;
      final name = entry.uri.pathSegments.last.replaceFirst(RegExp(r'\.json$'), '');
      try {
        docs[name] = jsonDecode(await entry.readAsString());
      } catch (_) {
        docs[name] = null; // corrupt file: start fresh rather than crash
      }
    }
    return JsonStore._(root, docs);
  }

  Map<String, dynamic>? doc(String name) => _docs[name] as Map<String, dynamic>?;

  Future<void> saveDoc(String name, Map<String, dynamic> value) {
    _docs[name] = value;
    return _write('${root.path}/$name.json', jsonEncode(value), name);
  }

  String blobPath(String name) => '${root.path}/books/$name';

  Future<String?> readBlob(String name) async {
    final f = File(blobPath(name));
    return await f.exists() ? f.readAsString() : null;
  }

  Future<void> writeBlob(String name, String contents) => _write(blobPath(name), contents, 'blob:$name');

  Future<void> writeBytes(String name, List<int> bytes) async {
    final f = File(blobPath(name));
    await f.writeAsBytes(bytes, flush: true);
  }

  Future<void> deleteBlobsWithPrefix(String prefix) async {
    final dir = Directory('${root.path}/books');
    await for (final e in dir.list()) {
      if (e is File && e.uri.pathSegments.last.startsWith(prefix)) await e.delete();
    }
  }

  /// Writes after the one before for the same file, whether or not that one
  /// went through: a save that fails (a full phone) doesn't stop the ones
  /// after it, and the latest copy lands once there's room again. A caller
  /// that waits hears of the failure; one that doesn't, isn't crashed by it.
  Future<void> _write(String path, String contents, String key) {
    final previous = _pending[key] ?? Future<void>.value();
    final next = previous.then((_) async {
      final tmp = File('$path.tmp');
      await tmp.writeAsString(contents, flush: true);
      await tmp.rename(path);
    });
    final settled = next.then<void>((_) {}, onError: (Object e) => debugPrint('Couldn’t save $key: $e'));
    _pending[key] = settled;
    settled.whenComplete(() {
      if (identical(_pending[key], settled)) _pending.remove(key);
    });
    return next;
  }

  /// Waits for all pending writes (used by tests and before app exit); a
  /// failed one doesn't throw here.
  Future<void> flush() => Future.wait(_pending.values.toList());
}
