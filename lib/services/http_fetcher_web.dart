import 'dart:js_interop';

@JS('fetch')
external JSPromise<_JsResponse> _jsFetch(JSString url);

extension type _JsResponse._(JSObject _) implements JSObject {
  external bool get ok;
  external JSPromise<JSString> text();
}

Future<String?> fetchText(
  String url, {
  Duration timeout = const Duration(seconds: 10),
  Map<String, String>? headers,
}) async {
  try {
    final response = await _jsFetch(url.toJS).toDart.timeout(timeout);
    if (!response.ok) return null;
    final body = await response.text().toDart.timeout(timeout);
    return body.toDart;
  } catch (_) {
    return null;
  }
}
