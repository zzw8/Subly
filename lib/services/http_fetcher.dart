export 'http_fetcher_stub.dart'
    if (dart.library.io) 'http_fetcher_io.dart'
    if (dart.library.js_interop) 'http_fetcher_web.dart';
