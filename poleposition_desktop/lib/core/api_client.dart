import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

const String apiBaseUrl = String.fromEnvironment(
  'API_BASE_URL',
  defaultValue: 'http://localhost:5000',
);

class ApiException implements Exception {
  final String message;
  final int? statusCode;
  ApiException(this.message, [this.statusCode]);

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient._();
  static final ApiClient instance = ApiClient._();

  static const _tokenKey = 'auth_token';
  String? _token;

  void Function()? onUnauthorized;

  bool get isLoggedIn => _token != null;

  Future<void> loadToken() async {
    final prefs = await SharedPreferences.getInstance();
    _token = prefs.getString(_tokenKey);
  }

  Future<void> setToken(String? token) async {
    _token = token;
    final prefs = await SharedPreferences.getInstance();
    if (token == null) {
      await prefs.remove(_tokenKey);
    } else {
      await prefs.setString(_tokenKey, token);
    }
  }

  Map<String, String> get _headers => {
        'Content-Type': 'application/json',
        if (_token != null) 'Authorization': 'Bearer $_token',
      };

  Uri _uri(String path, [Map<String, dynamic>? query]) {
    final q = query?.map((k, v) => MapEntry(k, v.toString()))
      ?..removeWhere((k, v) => v.isEmpty);
    return Uri.parse('$apiBaseUrl$path').replace(queryParameters: q);
  }

  Future<dynamic> get(String path, {Map<String, dynamic>? query}) =>
      _send(() => http.get(_uri(path, query), headers: _headers));

  Future<dynamic> post(String path, {Object? body}) => _send(() =>
      http.post(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<dynamic> put(String path, {Object? body}) => _send(() =>
      http.put(_uri(path), headers: _headers, body: jsonEncode(body ?? {})));

  Future<dynamic> delete(String path) =>
      _send(() => http.delete(_uri(path), headers: _headers));

  Future<List<int>> getBytes(String path, {Map<String, dynamic>? query}) async {
    try {
      final response = await http
          .get(_uri(path, query), headers: {
            'Accept': 'application/pdf',
            if (_token != null) 'Authorization': 'Bearer $_token',
          })
          .timeout(const Duration(seconds: 60));
      if (response.statusCode >= 200 && response.statusCode < 300) {
        return response.bodyBytes;
      }
      _handle(response);
      throw ApiException('Došlo je do greške (${response.statusCode}).');
    } on SocketException {
      throw ApiException('Nema veze sa serverom. Provjerite da je API pokrenut.');
    } on TimeoutException {
      throw ApiException('Generisanje izvještaja traje predugo. Pokušajte ponovo.');
    }
  }

  Future<dynamic> _send(Future<http.Response> Function() request) async {
    try {
      final response = await request().timeout(const Duration(seconds: 20));
      return _handle(response);
    } on SocketException {
      throw ApiException('Nema veze sa serverom. Provjerite da je API pokrenut.');
    } on TimeoutException {
      throw ApiException('Server ne odgovara. Pokušajte ponovo.');
    }
  }

  dynamic _handle(http.Response response) {
    final code = response.statusCode;
    final body = utf8.decode(response.bodyBytes);

    if (code >= 200 && code < 300) {
      return body.isEmpty ? null : jsonDecode(body);
    }

    if (code == 401) {
      if (_token != null) onUnauthorized?.call();
      throw ApiException('Neispravni podaci ili je sesija istekla.', code);
    }
    if (code == 403) {
      throw ApiException('Nemate dozvolu za ovu akciju.', code);
    }

    var message = 'Došlo je do greške ($code).';
    try {
      final json = jsonDecode(body);
      if (json is Map) {
        final errors = json['errors'];
        if (errors is Map && errors.isNotEmpty) {
          final first = errors.values.first;
          message = first is List ? first.first.toString() : first.toString();
        } else {
          message = (json['message'] ?? json['error'] ?? json['detail'] ??
                  json['title'] ?? message)
              .toString();
        }
      }
    } catch (_) {}
    throw ApiException(message, code);
  }
}