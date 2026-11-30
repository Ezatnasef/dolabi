import 'package:dolabi/core/services/web_try_on_image_store.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('IndexedDB saves, restores, and deletes try-on image bytes', () async {
    final store = createWebTryOnImageStore();
    final key = 'web-store-test-${DateTime.now().microsecondsSinceEpoch}';
    final bytes = Uint8List.fromList([0, 1, 2, 127, 128, 255]);

    await store.save(key, bytes);
    expect(await store.read(key), bytes);

    await store.delete(key);
    expect(await store.read(key), isNull);
  }, skip: !kIsWeb);
}
