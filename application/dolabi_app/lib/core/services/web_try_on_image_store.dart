import 'web_try_on_image_store_contract.dart';
import 'web_try_on_image_store_stub.dart'
    if (dart.library.js_interop) 'web_try_on_image_store_web.dart'
    as implementation;

export 'web_try_on_image_store_contract.dart';

WebTryOnImageStore createWebTryOnImageStore() =>
    implementation.createWebTryOnImageStore();
