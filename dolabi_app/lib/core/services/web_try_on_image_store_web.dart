import 'dart:async';
import 'dart:js_interop';
import 'dart:typed_data';

import 'package:web/web.dart' as web;

import 'web_try_on_image_store_contract.dart';

const _databaseName = 'dolabi_try_on_results';
const _objectStoreName = 'images';

WebTryOnImageStore createWebTryOnImageStore() => _IndexedDbTryOnImageStore();

class _IndexedDbTryOnImageStore implements WebTryOnImageStore {
  @override
  Future<void> delete(String key) async {
    await _runRequest('readwrite', (store) => store.delete(key.toJS));
  }

  @override
  Future<Uint8List?> read(String key) async {
    final result = await _runRequest<JSUint8Array>(
      'readonly',
      (store) => store.get(key.toJS),
    );
    return result?.toDart;
  }

  @override
  Future<void> save(String key, Uint8List bytes) async {
    await _runRequest('readwrite', (store) => store.put(bytes.toJS, key.toJS));
  }

  Future<T?> _runRequest<T extends JSAny>(
    String mode,
    web.IDBRequest Function(web.IDBObjectStore store) createRequest,
  ) async {
    final database = await _openDatabase();
    try {
      final transaction = database.transaction(_objectStoreName.toJS, mode);
      final request = createRequest(transaction.objectStore(_objectStoreName));
      final values = await Future.wait<Object?>([
        _requestResult(request),
        _transactionResult(transaction),
      ]);
      return values.first as T?;
    } finally {
      database.close();
    }
  }

  Future<web.IDBDatabase> _openDatabase() {
    final request = web.window.indexedDB.open(_databaseName, 1);
    final result = Completer<web.IDBDatabase>();
    request.onupgradeneeded = ((web.Event _) {
      (request.result as web.IDBDatabase).createObjectStore(_objectStoreName);
    }).toJS;
    request.onsuccess = ((web.Event _) {
      if (!result.isCompleted) {
        result.complete(request.result as web.IDBDatabase);
      }
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!result.isCompleted) {
        result.completeError(
          StateError(
            request.error?.message ?? 'Could not open browser image storage.',
          ),
        );
      }
    }).toJS;
    request.onblocked = ((web.Event _) {
      if (!result.isCompleted) {
        result.completeError(
          StateError('Browser image storage is blocked by another tab.'),
        );
      }
    }).toJS;
    return result.future;
  }

  Future<JSAny?> _requestResult(web.IDBRequest request) {
    final result = Completer<JSAny?>();
    request.onsuccess = ((web.Event _) {
      if (!result.isCompleted) result.complete(request.result);
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!result.isCompleted) {
        result.completeError(
          StateError(
            request.error?.message ?? 'Browser image storage request failed.',
          ),
        );
      }
    }).toJS;
    return result.future;
  }

  Future<void> _transactionResult(web.IDBTransaction transaction) {
    final result = Completer<void>();
    transaction.oncomplete = ((web.Event _) {
      if (!result.isCompleted) result.complete();
    }).toJS;
    transaction.onabort = ((web.Event _) {
      if (!result.isCompleted) {
        result.completeError(
          StateError(
            transaction.error?.message ?? 'Browser image storage was aborted.',
          ),
        );
      }
    }).toJS;
    transaction.onerror = ((web.Event _) {
      if (!result.isCompleted) {
        result.completeError(
          StateError(
            transaction.error?.message ?? 'Browser image storage failed.',
          ),
        );
      }
    }).toJS;
    return result.future;
  }
}
