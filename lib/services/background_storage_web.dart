import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'background_storage_base.dart';

/// Web: one IndexedDB record per slot (key = slot id). Images stay in this browser only.
BackgroundStorage createBackgroundStorage() => _IndexedDbBackgroundStorage();

class _IndexedDbBackgroundStorage implements BackgroundStorage {
  static const _databaseName = 'tlc_backgrounds';
  static const _storeName = 'backgrounds';

  Future<web.IDBDatabase> _open() {
    final completer = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(_databaseName, 1);
    request.onupgradeneeded = ((web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore(_storeName);
    }).toJS;
    request.onsuccess = ((web.Event _) {
      completer.complete(request.result as web.IDBDatabase);
    }).toJS;
    request.onerror = ((web.Event _) {
      completer.completeError(Exception('Could not open browser storage'));
    }).toJS;
    return completer.future;
  }

  /// Runs one request in its own transaction and returns its result once the transaction has committed.
  Future<JSAny?> _transact(
    String mode,
    web.IDBRequest Function(web.IDBObjectStore store) action,
  ) async {
    final db = await _open();
    final transaction = db.transaction(_storeName.toJS, mode);
    final request = action(transaction.objectStore(_storeName));
    final completer = Completer<JSAny?>();
    transaction.oncomplete = ((web.Event _) {
      completer.complete(request.result);
    }).toJS;
    transaction.onerror = ((web.Event _) {
      completer.completeError(Exception('Browser storage write failed'));
    }).toJS;
    transaction.onabort = ((web.Event _) {
      completer.completeError(Exception('Browser storage write was aborted'));
    }).toJS;
    final result = await completer.future;
    db.close();
    return result;
  }

  @override
  Future<Uint8List?> read(String key) async {
    final value = await _transact('readonly', (store) => store.get(key.toJS));
    if (value == null || !value.isA<JSUint8Array>()) return null;
    return (value as JSUint8Array).toDart;
  }

  @override
  Future<void> write(String key, Uint8List bytes) async {
    await _transact('readwrite', (store) => store.put(bytes.toJS, key.toJS));
  }

  @override
  Future<void> delete(String key) async {
    await _transact('readwrite', (store) => store.delete(key.toJS));
  }
}
