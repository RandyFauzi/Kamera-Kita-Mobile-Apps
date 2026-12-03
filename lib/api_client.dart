import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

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
  }
}
