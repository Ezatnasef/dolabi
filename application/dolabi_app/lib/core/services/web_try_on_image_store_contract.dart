import 'dart:typed_data';

abstract interface class WebTryOnImageStore {
  Future<void> save(String key, Uint8List bytes);

  Future<Uint8List?> read(String key);

  Future<void> delete(String key);
}
