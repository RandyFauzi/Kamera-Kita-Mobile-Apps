import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'pusher_service.dart';

class ApiClient {
  ApiClient._();

  static final ApiClient instance = ApiClient._();

  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'https://mobile.kamerakita.com/api',
  );

  final ValueNotifier<String?> tokenNotifier = ValueNotifier<String?>(null);
  final ValueNotifier<Map<String, dynamic>?> userNotifier =
      ValueNotifier<Map<String, dynamic>?>(null);

  Dio? _dio;

  bool get isAuthenticated => tokenNotifier.value != null;
  String? get token => tokenNotifier.value;
  Map<String, dynamic>? get currentUser => userNotifier.value;

  static void validateBaseUrl(String endpoint) {
    final uri = Uri.parse(endpoint);
    if (uri.scheme != 'https' &&
        !(uri.scheme == 'http' &&
            {'localhost', '127.0.0.1', '10.0.2.2'}.contains(uri.host))) {
      throw StateError('Server jarak jauh memerlukan HTTPS');
    }
  }

  Dio get dio {
    validateBaseUrl(baseUrl);
    return _dio ??= _createDio();
  }

  Dio _createDio() {
    final client = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        headers: const {'Accept': 'application/json'},
        connectTimeout: const Duration(seconds: 10),
        sendTimeout: const Duration(minutes: 15),
        receiveTimeout: const Duration(minutes: 3),
      ),
    );
    client.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) {
          final activeToken = tokenNotifier.value;
          if (activeToken != null &&
              !options.headers.containsKey('Authorization')) {
            options.headers['Authorization'] = 'Bearer $activeToken';
          }
          handler.next(options);
        },
        onError: (error, handler) {
          if (error.response?.statusCode == 401) {
            clearSession();
          }
          handler.next(error);
        },
      ),
    );
    return client;
  }

  static const _secureChannel = MethodChannel('kamerakita.ai/camera_sensor');
  static const _sessionKey = 'auth_session';

  Future<void> restoreSession({Dio? client}) async {
    if (kIsWeb) return;
    try {
      final raw = await _secureChannel.invokeMethod<String>('readSecureData', {
        'key': _sessionKey,
      });
      if (raw == null || raw.isEmpty) return;
      final decoded = jsonDecode(raw);
      if (decoded is! Map || decoded['token'] is! String) return;
      tokenNotifier.value = decoded['token'] as String;
      final rawUser = decoded['user'];
      userNotifier.value = rawUser is Map
          ? Map<String, dynamic>.from(rawUser)
          : null;
      unawaited(_refreshSessionInBackground(client: client));
    } catch (_) {
      // Ignore in widget tests without native handler.
    }
  }

  Future<void> _refreshSessionInBackground({Dio? client}) async {
    try {
      await PusherService.instance.connectIfAuthenticated();
      final res = await (client ?? dio).get<dynamic>('/mobile/me');
      if (res.data is Map && res.data['user'] is Map) {
        userNotifier.value = Map<String, dynamic>.from(
          res.data['user'] as Map,
        );
        await _persistSession();
      }
    } catch (_) {
      // Keep cached session usable offline; 401 is handled by interceptor.
    }
  }

  Future<void> _persistSession() async {
    if (kIsWeb || tokenNotifier.value == null) return;
    try {
      await _secureChannel.invokeMethod<bool>('saveSecureData', {
        'key': _sessionKey,
        'value': jsonEncode({
          'token': tokenNotifier.value,
          'user': userNotifier.value,
        }),
      });
    } catch (_) {
      // Ignore in widget tests.
    }
  }

  Future<Map<String, dynamic>> requestEmailOtp(
    String email, {
    Dio? client,
  }) async {
    final api = client ?? dio;
    final response = await api.post<dynamic>(
      '/mobile/auth/otp/send',
      data: {'email': email.trim().toLowerCase()},
    );
    final data = response.data;
    if (data is Map) return Map<String, dynamic>.from(data);
    return {'sent': true};
  }

  Future<Map<String, dynamic>?> verifyEmailOtp(
    String email,
    String code, {
    String? name,
    Dio? client,
  }) async {
    final api = client ?? dio;
    final response = await api.post<dynamic>(
      '/mobile/auth/otp/verify',
      data: {
        'email': email.trim().toLowerCase(),
        'code': code.trim(),
        if (name != null && name.trim().isNotEmpty) 'name': name.trim(),
      },
    );
    final data = response.data;
    if (data is! Map || data['token'] is! String) {
      throw StateError('Respons verifikasi OTP tidak valid');
    }
    tokenNotifier.value = data['token'] as String;
    final rawUser = data['user'];
    userNotifier.value = rawUser is Map
        ? Map<String, dynamic>.from(rawUser)
        : null;
    await _persistSession();
    await PusherService.instance.connectIfAuthenticated();
    return userNotifier.value;
  }

  Future<Map<String, dynamic>?> login(
    String email,
    String password, {
    Dio? client,
  }) async {
    final api = client ?? dio;
    final response = await api.post<dynamic>(
      '/mobile/login',
      data: {'email': email.trim(), 'password': password},
    );
    final data = response.data;
    if (data is! Map || data['token'] is! String) {
      throw StateError('Respons login tidak valid');
    }
    tokenNotifier.value = data['token'] as String;
    final rawUser = data['user'];
    userNotifier.value = rawUser is Map
        ? Map<String, dynamic>.from(rawUser)
        : null;
    await _persistSession();
    await PusherService.instance.connectIfAuthenticated();
    return userNotifier.value;
  }

  Future<void> logout({Dio? client}) async {
    if (isAuthenticated) {
      try {
        await (client ?? dio).post<dynamic>('/mobile/logout');
      } catch (_) {
        // Best-effort server revocation; always clear local session.
      }
    }
    clearSession();
  }

  void clearSession() {
    tokenNotifier.value = null;
    userNotifier.value = null;
    PusherService.instance.disconnect();
    if (!kIsWeb) {
      _secureChannel
          .invokeMethod<bool>('deleteSecureData', {'key': _sessionKey})
          .catchError((Object _) => false);
    }
  }
}
