import 'dart:io';
import 'dart:typed_data';

import 'package:path_provider/path_provider.dart';

import 'background_storage_base.dart';

/// Mobile and desktop: one .webp file per slot in the app documents folder.
BackgroundStorage createBackgroundStorage() => _FileBackgroundStorage();

class _FileBackgroundStorage implements BackgroundStorage {
  Future<File> _file(String key) async {
    final documents = await getApplicationDocumentsDirectory();
    return File('${documents.path}/backgrounds/$key.webp');
  }

  @override
  Future<Uint8List?> read(String key) async {
    final file = await _file(key);
    return await file.exists() ? file.readAsBytes() : null;
  }

  @override
  Future<void> write(String key, Uint8List bytes) async {
    final file = await _file(key);
    await file.parent.create(recursive: true);
    await file.writeAsBytes(bytes, flush: true);
  }

  @override
  Future<void> delete(String key) async {
    final file = await _file(key);
    if (await file.exists()) await file.delete();
  }
}
