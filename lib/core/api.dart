import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'e2e.dart';
import 'models.dart';

class ApiException implements Exception {
  ApiException(
    this.message, {
    this.code = '',
    this.status = 0,
    this.fields = const {},
    this.incident,
  });

  final String message;
  final String code;
  final int status;
  final Map<String, String> fields;
  final Incident? incident;

  @override
  String toString() => message;
}

const _configuredBase = String.fromEnvironment('API_BASE_URL');

String defaultApiBaseUrl() {
  if (_configuredBase.isNotEmpty) return _configuredBase;
  if (kIsWeb) return 'http://localhost:8080';
  if (defaultTargetPlatform == TargetPlatform.android) {
    return 'http://10.0.2.2:8080';
  }
  return 'http://localhost:8080';
}

class ApiClient {
  ApiClient({String? baseUrl})
    : baseUrl = (baseUrl ?? defaultApiBaseUrl()).replaceAll(RegExp(r'/$'), '');

  final String baseUrl;
  String? token;

  Uri _uri(String path, [Map<String, String>? query]) => Uri.parse(
    '$baseUrl$path',
  ).replace(queryParameters: query?.isEmpty == true ? null : query);

  /// WebSocket endpoint used for live incident updates. Authentication is
  /// carried in a WebSocket subprotocol, not the URL.
  Uri liveEventsUri() {
    final base = Uri.parse(baseUrl);
    return base.replace(
      scheme: base.scheme == 'https' ? 'wss' : 'ws',
      path: '/api/events/ws',
      query: '',
    );
  }

  Map<String, String> get _headers => {
    'Content-Type': 'application/json',
    'Accept': 'application/json',
    if (token != null) 'Authorization': 'Bearer $token',
  };

  String _cacheKey(String method, String path, Map<String, String>? query) {
    final q = (query?.entries ?? const Iterable.empty())
        .map((e) => '${e.key}=${e.value}')
        .join('&');
    return '$method|$path|$q';
  }

  Future<String?> _cachedBody(String key) async {
    final prefs = await SharedPreferences.getInstance();
    final body = prefs.getString('boame_cache_$key');
    final storedAt = prefs.getInt('boame_cache_${key}_at') ?? 0;
    if (body == null) return null;
    if (DateTime.now().millisecondsSinceEpoch - storedAt >
        const Duration(minutes: 5).inMilliseconds) {
      return null;
    }
    return body;
  }

  Future<void> _storeCachedBody(String key, String body) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('boame_cache_$key', body);
    await prefs.setInt(
      'boame_cache_${key}_at',
      DateTime.now().millisecondsSinceEpoch,
    );
  }

  Future<void> _clearCachedBodies() async {
    final prefs = await SharedPreferences.getInstance();
    final keys = prefs.getKeys().where(
      (key) => key.startsWith('boame_cache_'),
    );
    for (final key in keys) {
      await prefs.remove(key);
    }
  }

  Future<dynamic> _send(
    String method,
    String path, {
    Object? body,
    Map<String, String>? query,
    Duration? timeout,
  }) async {
    final cacheKey = _cacheKey(method, path, query);
    final request = http.Request(method, _uri(path, query));
    request.headers.addAll(_headers);
    if (body != null) request.body = jsonEncode(body);
    try {
      final streamed = await request.send().timeout(
        timeout ?? const Duration(seconds: 20),
      );
      final response = await http.Response.fromStream(streamed);
      if (method == 'GET' &&
          response.statusCode >= 200 &&
          response.statusCode < 300) {
        unawaited(_storeCachedBody(cacheKey, response.body));
      }
      final decoded = _decode(response);
      if (method != 'GET') {
        unawaited(_clearCachedBodies());
      }
      return decoded;
    } on TimeoutException {
      if (method == 'GET') {
        final cached = await _cachedBody(cacheKey);
        if (cached != null) {
          try {
            return jsonDecode(cached);
          } catch (_) {}
        }
      }
      throw ApiException(
        'The request timed out. Check your connection and try again.',
        code: 'timeout',
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      if (method == 'GET') {
        final cached = await _cachedBody(cacheKey);
        if (cached != null) {
          try {
            return jsonDecode(cached);
          } catch (_) {}
        }
      }
      throw ApiException(
        'Could not reach BoaMe. Check your internet connection.',
        code: 'network_error',
      );
    }
  }

  dynamic _decode(http.Response response) {
    dynamic data;
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = null;
      }
    }
    if (response.statusCode >= 200 && response.statusCode < 300) return data;
    final map = data is Map<String, dynamic> ? data : <String, dynamic>{};
    final fields = <String, String>{};
    final rawFields = map['fields'];
    if (rawFields is Map) {
      rawFields.forEach(
        (key, value) => fields[key.toString()] = value.toString(),
      );
    }
    throw ApiException(
      map['error']?.toString() ?? 'Something went wrong. Please try again.',
      code: map['code']?.toString() ?? '',
      status: response.statusCode,
      fields: fields,
      incident: map['incident'] is Map
          ? Incident.fromJson(Map<String, dynamic>.from(map['incident'] as Map))
          : null,
    );
  }

  Future<Map<String, dynamic>> login(String email, String password) async {
    final data = await _send(
      'POST',
      '/api/auth/login',
      body: {'email': email, 'password': password},
    );
    return Map<String, dynamic>.from(data as Map);
  }

  Future<Map<String, dynamic>> registerCitizen({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required String password,
    String nationalId = '',
    XFile? idDocument,
  }) async {
    if (idDocument == null) {
      final data = await _send(
        'POST',
        '/api/auth/register',
        body: {
          'first_name': firstName,
          'last_name': lastName,
          'email': email,
          'phone': phone,
          'password': password,
          'national_id': nationalId,
        },
      );
      return Map<String, dynamic>.from(data as Map);
    }
    final request = http.MultipartRequest('POST', _uri('/api/auth/register'));
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll({
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'phone': phone,
      'password': password,
      'national_id': nationalId,
    });
    request.files.add(
      http.MultipartFile.fromBytes(
        'id_document',
        await idDocument.readAsBytes(),
        filename: idDocument.name,
      ),
    );
    try {
      final streamed = await request.send().timeout(
        const Duration(seconds: 30),
      );
      return Map<String, dynamic>.from(
        _decode(await http.Response.fromStream(streamed)) as Map,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
        'Could not complete registration. Check your connection.',
        code: 'network_error',
      );
    }
  }

  Future<User> me() async {
    final data = await _send('GET', '/api/auth/me');
    return User.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<List<Incident>> incidents({
    String scope = 'all',
    String category = 'all',
    String q = '',
  }) async {
    final data = await _send(
      'GET',
      '/api/incidents',
      query: {
        'scope': scope,
        'category': category,
        if (q.isNotEmpty) 'q': q,
        'limit': '100',
      },
    );
    final list = ((data as Map)['incidents'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Incident.fromJson(Map<String, dynamic>.from(e)))
        .toList();
    return Future.wait(list.map(_open));
  }

  Future<Incident?> activeIncident() async {
    final data = await _send('GET', '/api/incidents/active');
    final raw = (data as Map)['incident'];
    return raw is Map
        ? _open(Incident.fromJson(Map<String, dynamic>.from(raw)))
        : null;
  }

  Future<Incident> incident(String id) async {
    final data = await _send('GET', '/api/incidents/$id');
    return _open(Incident.fromJson(Map<String, dynamic>.from(data as Map)));
  }

  /// Public keys of the response agencies, used to seal an alert so only the
  /// responding agency can read it.
  Future<Map<String, String>> agencyKeys() async {
    final data = await _send('GET', '/api/agencies/keys');
    final keys = <String, String>{};
    for (final entry in ((data as Map)['keys'] as List? ?? const [])) {
      if (entry is! Map) continue;
      final agency = entry['agency']?.toString() ?? '';
      final key = entry['public_key']?.toString() ?? '';
      if (agency.isNotEmpty && key.isNotEmpty) keys[agency] = key;
    }
    return keys;
  }

  /// Opens the device's own copy of a sealed incident, if there is one.
  Future<Incident> _open(Incident incident) async {
    if (incident.envelope == null) return incident;
    final content = await E2E.instance.open(incident.envelope);
    return content == null ? incident : incident.withContent(content);
  }

  Future<Incident> createIncident({
    required String category,
    required String description,
    required double lat,
    required double lng,
    required double accuracy,
    required String locationNote,
    required String clientToken,
    // Tells responders the position is not a real GPS fix yet; the exact one
    // is attached later with updateIncidentLocation.
    bool locationPending = false,
    // The end-to-end sealed payload. When present the plaintext arguments
    // above stay on the device and the API only stores ciphertext.
    Map<String, dynamic>? envelope,
  }) async {
    final data = await _send(
      'POST',
      '/api/incidents',
      body: {
        'category': category,
        'description': envelope == null ? description : '',
        'lat': envelope == null ? lat : 0,
        'lng': envelope == null ? lng : 0,
        'accuracy': envelope == null ? accuracy : 0,
        'location_note': envelope == null ? locationNote : '',
        'location_pending': locationPending,
        'client_token': clientToken,
        'envelope': ?envelope,
      },
    );
    return _open(Incident.fromJson(Map<String, dynamic>.from(data as Map)));
  }

  Future<Incident> cancelIncident(String id) async {
    final data = await _send('POST', '/api/incidents/$id/cancel');
    return _open(Incident.fromJson(Map<String, dynamic>.from(data as Map)));
  }

  /// Attaches a later, exact GPS fix to an alert that went out with an
  /// approximate position.
  Future<Incident> updateIncidentLocation({
    required String id,
    required double lat,
    required double lng,
    required double accuracy,
    String locationNote = '',
    Map<String, dynamic>? envelope,
  }) async {
    final data = await _send(
      'POST',
      '/api/incidents/$id/location',
      body: envelope != null
          ? {'envelope': envelope}
          : {
              'lat': lat,
              'lng': lng,
              'accuracy': accuracy,
              if (locationNote.isNotEmpty) 'location_note': locationNote,
            },
    );
    return _open(Incident.fromJson(Map<String, dynamic>.from(data as Map)));
  }

  Future<Attachment> uploadAttachment(String incidentId, XFile file) async {
    final request = http.MultipartRequest(
      'POST',
      _uri('/api/incidents/$incidentId/attachments'),
    );
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        await file.readAsBytes(),
        filename: file.name,
      ),
    );
    try {
      final streamed = await request.send().timeout(
        const Duration(seconds: 40),
      );
      final data = _decode(await http.Response.fromStream(streamed));
      final map = Map<String, dynamic>.from(data as Map);
      return Attachment(
        id: map['id']?.toString() ?? '',
        filename: map['filename']?.toString() ?? file.name,
        contentType:
            map['content_type']?.toString() ??
            file.mimeType ??
            'application/octet-stream',
        size: (map['size'] as num?)?.toInt() ?? 0,
      );
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
        'The attachment could not be uploaded.',
        code: 'network_error',
      );
    }
  }

  Future<List<Report>> reports() async {
    final data = await _send('GET', '/api/reports');
    return ((data as Map)['reports'] as List? ?? const [])
        .whereType<Map>()
        .map((e) => Report.fromJson(Map<String, dynamic>.from(e)))
        .toList();
  }

  Future<Report> createReport({
    required String category,
    required String description,
  }) async {
    final data = await _send(
      'POST',
      '/api/reports',
      body: {'category': category, 'description': description},
    );
    return Report.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<User> updateProfile({
    required String firstName,
    required String lastName,
    required String phone,
    String email = '',
    String nationalId = '',
  }) async {
    final data = await _send(
      'PATCH',
      '/api/auth/profile',
      body: {
        'first_name': firstName,
        'last_name': lastName,
        'email': email,
        'phone': phone,
        'national_id': nationalId,
      },
    );
    return User.fromJson(Map<String, dynamic>.from(data as Map));
  }

  Future<User> uploadProfilePhoto(XFile file) async {
    final request = http.MultipartRequest(
      'POST',
      _uri('/api/auth/profile-photo'),
    );
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.files.add(
      http.MultipartFile.fromBytes(
        'file',
        await file.readAsBytes(),
        filename: file.name,
      ),
    );
    try {
      final streamed = await request.send().timeout(
        const Duration(seconds: 40),
      );
      final data = _decode(await http.Response.fromStream(streamed));
      return User.fromJson(Map<String, dynamic>.from(data as Map));
    } on ApiException {
      rethrow;
    } catch (_) {
      throw ApiException(
        'The photo could not be uploaded.',
        code: 'network_error',
      );
    }
  }

  Future<void> changePassword({
    required String current,
    required String next,
  }) async {
    await _send(
      'POST',
      '/api/auth/change-password',
      body: {'current_password': current, 'new_password': next},
    );
  }

  Future<User> updateSettings(Map<String, dynamic> settings) async {
    final data = await _send('PUT', '/api/auth/settings', body: settings);
    return User.fromJson(Map<String, dynamic>.from(data as Map));
  }

  static String newClientToken() {
    final random = Random.secure();
    final bytes = List<int>.generate(20, (_) => random.nextInt(256));
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }
}
