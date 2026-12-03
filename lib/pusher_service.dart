import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'api_client.dart';

class PusherEvent {
  const PusherEvent({
    required this.channel,
    required this.event,
    required this.data,
  });

  final String channel;
  final String event;
  final Map<String, dynamic> data;
}

/// Lightweight Pusher Channels WebSocket client (protocol v7) for real-time
/// clip review updates, support chat, and task catalog sync without native
/// plugin conflicts.
class PusherService {
  PusherService._();

  static final PusherService instance = PusherService._();

  static const String pusherKey = String.fromEnvironment(
    'PUSHER_APP_KEY',
    defaultValue: '',
  );
  static const String pusherCluster = String.fromEnvironment(
    'PUSHER_APP_CLUSTER',
    defaultValue: 'ap1',
  );

  final StreamController<PusherEvent> _events =
      StreamController<PusherEvent>.broadcast();
  Stream<PusherEvent> get events => _events.stream;

  WebSocket? _socket;
  StreamSubscription<dynamic>? _subscription;
  Timer? _pingTimer;
  Timer? _reconnectTimer;
  String? _socketId;
  bool _manualDisconnect = false;
  int _reconnectAttempts = 0;

  bool get isConfigured => pusherKey.isNotEmpty;
  bool get isConnected => _socket != null && _socketId != null;

  Future<void> connectIfAuthenticated() async {
    if (kIsWeb || !isConfigured || !ApiClient.instance.isAuthenticated) {
      return;
    }
    _manualDisconnect = false;
    await _connect();
  }

  Future<void> _connect() async {
    if (_socket != null) return;
    final uri = Uri.parse(
      'wss://ws-$pusherCluster.pusher.com/app/$pusherKey?protocol=7&client=dart&version=1.0&flash=false',
    );
    try {
      _socket = await WebSocket.connect(uri.toString());
      _reconnectAttempts = 0;
      _subscription = _socket!.listen(
        _handleMessage,
        onDone: _scheduleReconnect,
        onError: (_) => _scheduleReconnect(),
        cancelOnError: true,
      );
      _pingTimer?.cancel();
      _pingTimer = Timer.periodic(const Duration(seconds: 30), (_) {
        _send({'event': 'pusher:ping', 'data': {}});
      });
    } catch (_) {
      _scheduleReconnect();
    }
  }

  void _handleMessage(dynamic raw) {
    if (raw is! String) return;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! Map) return;
      final eventName = decoded['event']?.toString() ?? '';
      final channel = decoded['channel']?.toString() ?? '';
      final rawData = decoded['data'];
      final Map<String, dynamic> data = rawData is String
          ? (jsonDecode(rawData) as Map?)?.cast<String, dynamic>() ?? {}
          : (rawData is Map ? Map<String, dynamic>.from(rawData) : {});

      if (eventName == 'pusher:connection_established') {
        _socketId = data['socket_id']?.toString();
        _subscribeUserChannel();
        return;
      }
      if (eventName == 'pusher:ping') {
        _send({'event': 'pusher:pong', 'data': {}});
        return;
      }
      if (eventName.startsWith('pusher:') ||
          eventName.startsWith('pusher_internal:')) {
        return;
      }
      _events.add(PusherEvent(channel: channel, event: eventName, data: data));
    } catch (_) {
      // Ignore malformed frames.
    }
  }

  Future<void> _subscribeUserChannel() async {
    final socketId = _socketId;
    final userId = ApiClient.instance.currentUser?['id'];
    if (socketId == null || userId == null) return;
    final channelName = 'private-user.$userId';
    try {
      final res = await ApiClient.instance.dio.post<dynamic>(
        '/broadcasting/auth',
        data: {'socket_id': socketId, 'channel_name': channelName},
      );
      final auth = res.data is Map ? (res.data as Map)['auth']?.toString() : null;
      if (auth != null) {
        _send({
          'event': 'pusher:subscribe',
          'data': {'channel': channelName, 'auth': auth},
        });
      }
    } catch (_) {
      // Best-effort private channel subscription.
    }
  }

  void _send(Map<String, dynamic> payload) {
    try {
      _socket?.add(jsonEncode(payload));
    } catch (_) {
      // Ignore send failures on closing socket.
    }
  }

  void _scheduleReconnect() {
    _cleanupSocket();
    if (_manualDisconnect || !ApiClient.instance.isAuthenticated) return;
    final delaySec = (2 << _reconnectAttempts).clamp(2, 60);
    _reconnectAttempts++;
    _reconnectTimer?.cancel();
    _reconnectTimer = Timer(Duration(seconds: delaySec), _connect);
  }

  void _cleanupSocket() {
    _pingTimer?.cancel();
    _pingTimer = null;
    _subscription?.cancel();
    _subscription = null;
    _socket?.close();
    _socket = null;
    _socketId = null;
  }

  Future<void> disconnect() async {
    _manualDisconnect = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _cleanupSocket();
  }
}
