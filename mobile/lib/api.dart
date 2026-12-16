import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

class ApiException implements Exception {
  final int status;
  final String message;
  ApiException(this.status, this.message);

  /// true when the phone could not reach the server at all (offline mode kicks in)
  bool get isNetwork => status == 0;

  @override
  String toString() => message;
}

class ApiClient {
  String baseUrl;
  String? token;
  void Function()? onUnauthorized;

  ApiClient({required this.baseUrl, this.token});

  Future<Map<String, dynamic>> get(String path, [Map<String, String>? query]) => _send('GET', path, query: query);
  Future<Map<String, dynamic>> post(String path, [Object? body]) => _send('POST', path, body: body ?? <String, dynamic>{});
  Future<Map<String, dynamic>> patch(String path, Object body) => _send('PATCH', path, body: body);

  Future<Map<String, dynamic>> _send(String method, String path, {Map<String, String>? query, Object? body}) async {
    final base = baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    var uri = Uri.parse('$base$path');
    if (query != null && query.isNotEmpty) uri = uri.replace(queryParameters: query);
    final headers = <String, String>{'Accept': 'application/json'};
    if (body != null) headers['Content-Type'] = 'application/json';
    if (token != null) headers['Authorization'] = 'Bearer $token';

    http.Response res;
    try {
      final req = http.Request(method, uri)..headers.addAll(headers);
      if (body != null) req.body = jsonEncode(body);
      res = await http.Response.fromStream(await req.send().timeout(const Duration(seconds: 12)));
    } on SocketException {
      throw ApiException(0, 'No connection to server');
    } on TimeoutException {
      throw ApiException(0, 'Server did not respond');
    } on http.ClientException {
      throw ApiException(0, 'No connection to server');
    }

    final dynamic data = res.body.isEmpty ? <String, dynamic>{} : jsonDecode(utf8.decode(res.bodyBytes));
    if (res.statusCode >= 400) {
      if (res.statusCode == 401) onUnauthorized?.call();
      var msg = 'Error ${res.statusCode}';
      if (data is Map) {
        final errors = data['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          msg = first is List && first.isNotEmpty ? first.first.toString() : msg;
        } else if (data['message'] != null) {
          msg = data['message'].toString();
        }
      }
      throw ApiException(res.statusCode, msg);
    }
    return data is Map<String, dynamic> ? data : <String, dynamic>{'data': data};
  }
}
