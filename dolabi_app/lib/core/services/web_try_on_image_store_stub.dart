import 'dart:typed_data';

import 'web_try_on_image_store_contract.dart';

WebTryOnImageStore createWebTryOnImageStore() => const _UnsupportedImageStore();

class _UnsupportedImageStore implements WebTryOnImageStore {
  const _UnsupportedImageStore();

  @override
  Future<void> delete(String key) async {
    throw UnsupportedError('Browser image storage is only available on Web.');
  }

  @override
  Future<Uint8List?> read(String key) async {
    throw UnsupportedError('Browser image storage is only available on Web.');
  }

  @override
  Future<void> save(String key, Uint8List bytes) async {
    throw UnsupportedError('Browser image storage is only available on Web.');
  }
}
