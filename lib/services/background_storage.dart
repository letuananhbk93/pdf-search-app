// Web (dart:js_interop) keeps images in IndexedDB. Mobile and desktop keep them in the app documents folder.
export 'background_storage_io.dart'
    if (dart.library.js_interop) 'background_storage_web.dart';
