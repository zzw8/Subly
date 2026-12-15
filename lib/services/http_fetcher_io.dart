import 'dart:convert';
import 'dart:io';

Future<String?> fetchText(
  String url, {
  Duration timeout = const Duration(seconds: 10),
  Map<String, String>? headers,
}) async {
  final client = HttpClient();
  client.connectionTimeout = timeout;
  try {
    final uri = Uri.parse(url);
    final request = await client.getUrl(uri).timeout(timeout);
    request.headers.set(HttpHeaders.acceptHeader, 'application/json');
    request.headers.set(HttpHeaders.userAgentHeader, 'Subly/1.0');
    headers?.forEach((k, v) => request.headers.set(k, v));
    final response = await request.close().timeout(timeout);
    if (response.statusCode < 200 || response.statusCode >= 300) {
      return null;
    }
    final bytes = await response
        .fold<List<int>>([], (acc, chunk) => acc..addAll(chunk))
        .timeout(timeout);
    return utf8.decode(bytes, allowMalformed: true);
  } catch (_) {
    return null;
  } finally {
    client.close(force: true);
  }
}
