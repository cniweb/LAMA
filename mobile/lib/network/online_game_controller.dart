import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'lama_api_client.dart';
import 'server_config_store.dart';

/// Factory-Signatur zum Erzeugen eines [WebSocketChannel] (ermöglicht saubere
/// Injektion eines Fake-Channels in Unit-Tests).
typedef WebSocketChannelFactory = WebSocketChannel Function(Uri uri);

/// Echtzeit-Multiplayer-Controller gegen das LAMA Cloudflare Worker Backend
/// (Durable Objects + WebSocket Hibernation API).
///
/// Unterstützt:
/// - Exaktes JSON-Wire-Protokoll (`JOIN_ROOM`, `START_GAME`, `PLAY_CARD`,
///   `DRAW_CARD`, `FOLD`, `DISCARD_CHIP`, `NEXT_ROUND`, `EXCHANGE_CHIPS`,
///   `NEW_GAME`, `LEAVE_ROOM` sowie `STATE_UPDATE`, `ERROR`, `NOTIFICATION`)
/// - Exponentiellen Auto-Reconnect (1s -> 30s + Jitter), analog zu `useGameSocket.ts`
/// - App-Lifecycle-Integration (`WidgetsBindingObserver`) zum Pausieren von
///   Reconnects im Hintergrund und sofortigen Wiederverbinden bei Rückkehr.
class OnlineGameController extends GameSessionController
    with WidgetsBindingObserver {
  static const int baseReconnectMs = 1000;
  static const int maxReconnectMs = 30000;
  static const int reconnectJitterMs = 500;

  final String serverBaseUrl;
  final String roomCode;
  final String playerName;
  final String sessionId;
  final GameVariant variant;
  final WebSocketChannelFactory _channelFactory;
  final Random _random;

  ClientRoomView? _roomState;
  bool _isConnected = false;
  bool _isConnecting = false;
  String? _errorMessage;
  GameNotification? _latestNotification;

  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _subscription;
  Future<void>? _connectingFuture;
  Timer? _reconnectTimer;
  int _reconnectAttempt = 0;
  int _connectionGeneration = 0;

  bool _hasLeftRoom = false;
  bool _disposed = false;
  bool _isAppInBackground = false;
  bool _observerRegistered = false;

  OnlineGameController({
    required String serverBaseUrl,
    required String roomCode,
    required String playerName,
    required String sessionId,
    this.variant = GameVariant.classic,
    WebSocketChannel Function(Uri)? channelFactory,
    Random? random,
  })  : serverBaseUrl = ServerConfigStore.normalizeServerUrl(serverBaseUrl),
        roomCode = roomCode.trim().toUpperCase(),
        playerName = playerName.trim().isEmpty ? 'Spieler' : playerName.trim(),
        sessionId = sessionId.trim(),
        _channelFactory = channelFactory ?? WebSocketChannel.connect,
        _random = random ?? Random() {
    _registerLifecycleObserver();
  }

  void _registerLifecycleObserver() {
    try {
      WidgetsBinding.instance.addObserver(this);
      _observerRegistered = true;
    } catch (_) {
      // In reinen Dart-Unit-Tests ohne initialisiertes WidgetsBinding sicher ignorieren.
    }
  }

  void _unregisterLifecycleObserver() {
    if (!_observerRegistered) {
      return;
    }
    try {
      WidgetsBinding.instance.removeObserver(this);
    } catch (_) {
      // Ignorieren, falls Binding bereits abgebaut.
    }
    _observerRegistered = false;
  }

  @override
  ClientRoomView? get roomState => _roomState;

  @override
  bool get isConnected => _isConnected;

  @override
  bool get isConnecting => _isConnecting;

  @override
  bool get isOfflineMode => false;

  @override
  String? get errorMessage => _errorMessage;

  @override
  GameNotification? get latestNotification => _latestNotification;

  /// Direkter Einladungs-Link für Browser & Mobile.
  String get inviteUrl => '$serverBaseUrl/?room=$roomCode';

  @override
  String? get shareableInviteText =>
      'Spiel mit mir L.A.M.A.! 🦙\nRaum-Code: $roomCode\n$serverBaseUrl/?room=$roomCode';

  /// Aktuelle Anzahl aufeinanderfolgender Reconnect-Versuche (0 wenn verbunden).
  @visibleForTesting
  int get reconnectAttempt => _reconnectAttempt;

  /// Gibt an, ob aktuell ein Reconnect-Timer geplant ist.
  @visibleForTesting
  bool get hasPendingReconnect => _reconnectTimer?.isActive ?? false;

  /// Berechnet das exponentielle Backoff-Intervall (1s, 2s, 4s, 8s, 16s, max 30s + Jitter).
  Duration computeReconnectDelay(int attempt) {
    final clampedShift = attempt < 0 ? 0 : (attempt > 5 ? 5 : attempt);
    final exponentialMs = baseReconnectMs * (1 << clampedShift);
    final cappedMs =
        exponentialMs > maxReconnectMs ? maxReconnectMs : exponentialMs;
    final jitterMs = _random.nextInt(reconnectJitterMs + 1);
    return Duration(milliseconds: cappedMs + jitterMs);
  }

  /// Öffnet die WebSocket-Verbindung zum Raum, sendet `JOIN_ROOM` und lauscht
  /// auf `STATE_UPDATE`, `ERROR` und `NOTIFICATION` Frames.
  Future<void> connect() {
    if (_disposed || _hasLeftRoom || roomCode.isEmpty) {
      return Future<void>.value();
    }
    if (_isConnected && _channel != null) {
      return Future<void>.value();
    }
    final inFlight = _connectingFuture;
    if (inFlight != null) {
      return inFlight;
    }

    final future = _performConnect();
    _connectingFuture = future;
    future.whenComplete(() {
      if (identical(_connectingFuture, future)) {
        _connectingFuture = null;
      }
    });
    return future;
  }

  Future<void> _performConnect() async {
    _cancelReconnectTimer();
    final generation = ++_connectionGeneration;

    await _teardownActiveSocket();
    if (_disposed || _hasLeftRoom || generation != _connectionGeneration) {
      return;
    }

    _isConnecting = true;
    notifyListeners();

    final wsUri = LamaApiClient(baseUrl: serverBaseUrl).buildWebSocketUri(
      roomCode: roomCode,
      sessionId: sessionId,
      playerName: playerName,
      variant: variant,
    );

    WebSocketChannel channel;
    try {
      channel = _channelFactory(wsUri);
    } catch (_) {
      if (_disposed || _hasLeftRoom || generation != _connectionGeneration) {
        return;
      }
      _isConnected = false;
      _isConnecting = false;
      _errorMessage = 'Verbindung zum Server fehlgeschlagen.';
      notifyListeners();
      _scheduleReconnect();
      return;
    }

    _channel = channel;
    _subscription = channel.stream.listen(
      (dynamic rawFrame) => _handleIncomingFrame(rawFrame, generation),
      onError: (Object error, StackTrace stackTrace) =>
          _handleSocketError(error, generation),
      onDone: () => _handleSocketDone(generation),
      cancelOnError: false,
    );

    try {
      await channel.ready;
    } catch (_) {
      if (_disposed || _hasLeftRoom || generation != _connectionGeneration) {
        return;
      }
      _isConnected = false;
      _isConnecting = false;
      _errorMessage = 'Verbindung zum Server fehlgeschlagen.';
      await _teardownActiveSocket();
      if (_disposed) {
        return;
      }
      notifyListeners();
      _scheduleReconnect();
      return;
    }

    if (_disposed || _hasLeftRoom || generation != _connectionGeneration) {
      return;
    }

    _reconnectAttempt = 0;
    _isConnecting = false;
    _isConnected = true;
    _errorMessage = null;
    notifyListeners();

    _sendRawMessage(<String, dynamic>{
      'type': 'JOIN_ROOM',
      'roomCode': roomCode,
      'playerName': playerName,
      'sessionId': sessionId,
    });
  }

  void _handleIncomingFrame(dynamic rawFrame, int generation) {
    if (_disposed || _hasLeftRoom || generation != _connectionGeneration) {
      return;
    }

    String jsonText;
    if (rawFrame is String) {
      jsonText = rawFrame;
    } else if (rawFrame is List<int>) {
      jsonText = utf8.decode(rawFrame);
    } else {
      jsonText = rawFrame.toString();
    }

    Map<String, dynamic> message;
    try {
      final decoded = jsonDecode(jsonText);
      if (decoded is! Map) {
        return;
      }
      message = Map<String, dynamic>.from(decoded);
    } catch (_) {
      return;
    }

    final type = message['type'] as String?;
    switch (type) {
      case 'STATE_UPDATE':
        final rawState = message['state'];
        if (rawState is Map) {
          try {
            _roomState = ClientRoomView.fromJson(
              rawState is Map<String, dynamic>
                  ? rawState
                  : Map<String, dynamic>.from(rawState),
            );
            _isConnected = true;
            _isConnecting = false;
            _reconnectAttempt = 0;
            notifyListeners();
          } catch (_) {
            _errorMessage = 'Spielzustand konnte nicht gelesen werden.';
            notifyListeners();
          }
        }
      case 'ERROR':
        final errorText =
            (message['message'] as String?) ?? 'Aktion fehlgeschlagen.';
        _errorMessage = errorText;
        notifyListeners();
      case 'NOTIFICATION':
        final text = (message['text'] as String?) ?? '';
        final tone = NotificationTone.fromWire(message['tone'] as String?);
        _latestNotification = GameNotification(
          text: text,
          tone: tone,
          timestamp: DateTime.now(),
        );
        notifyListeners();
    }
  }

  void _handleSocketError(Object error, int generation) {
    if (_disposed || _hasLeftRoom || generation != _connectionGeneration) {
      return;
    }
    _isConnected = false;
    _isConnecting = false;
    _errorMessage = 'Verbindung zum Server unterbrochen.';
    notifyListeners();
    _scheduleReconnect();
  }

  void _handleSocketDone(int generation) {
    if (_disposed || _hasLeftRoom || generation != _connectionGeneration) {
      return;
    }
    _isConnected = false;
    _isConnecting = false;
    _channel = null;
    _subscription = null;
    notifyListeners();
    _scheduleReconnect();
  }

  void _scheduleReconnect() {
    _cancelReconnectTimer();
    if (_disposed || _hasLeftRoom || _isAppInBackground || roomCode.isEmpty) {
      return;
    }
    final delay = computeReconnectDelay(_reconnectAttempt);
    _reconnectAttempt += 1;
    _reconnectTimer = Timer(delay, () {
      if (_disposed || _hasLeftRoom || _isAppInBackground) {
        return;
      }
      unawaited(connect());
    });
  }

  void _cancelReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  Future<void> _teardownActiveSocket() async {
    final sub = _subscription;
    final ch = _channel;
    _subscription = null;
    _channel = null;
    if (sub != null) {
      try {
        await sub.cancel();
      } catch (_) {}
    }
    if (ch != null) {
      try {
        await ch.sink.close();
      } catch (_) {}
    }
  }

  void _sendAction(Map<String, dynamic> payload) {
    if (_disposed || _hasLeftRoom) {
      return;
    }
    if (!_isConnected || _channel == null) {
      _errorMessage = 'Keine Verbindung zum Server. Verbinde erneut...';
      notifyListeners();
      if (!_isConnecting && !_isAppInBackground) {
        unawaited(connect());
      }
      return;
    }
    _sendRawMessage(payload);
  }

  void _sendRawMessage(Map<String, dynamic> payload) {
    final activeChannel = _channel;
    if (activeChannel == null) {
      return;
    }
    try {
      activeChannel.sink.add(jsonEncode(payload));
    } catch (_) {
      _isConnected = false;
      _errorMessage = 'Nachricht konnte nicht gesendet werden.';
      notifyListeners();
      _scheduleReconnect();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_disposed || _hasLeftRoom) {
      return;
    }
    switch (state) {
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        _isAppInBackground = true;
        _cancelReconnectTimer();
      case AppLifecycleState.resumed:
        _isAppInBackground = false;
        if (!_isConnected && !_isConnecting) {
          _reconnectAttempt = 0;
          _cancelReconnectTimer();
          unawaited(connect());
        }
      case AppLifecycleState.inactive:
        // Kurzzeitiger Übergangszustand (z. B. Kontrollzentrum / System-Overlay):
        // bestehende Verbindung offen lassen.
        break;
    }
  }

  @override
  Future<void> startGame() async {
    _sendAction(const <String, dynamic>{'type': 'START_GAME'});
  }

  @override
  Future<void> playCard(CardValue card) async {
    _sendAction(<String, dynamic>{
      'type': 'PLAY_CARD',
      'card': card.toJson(),
    });
  }

  @override
  Future<void> drawCard() async {
    _sendAction(const <String, dynamic>{'type': 'DRAW_CARD'});
  }

  @override
  Future<void> fold() async {
    _sendAction(const <String, dynamic>{'type': 'FOLD'});
  }

  @override
  Future<void> discardChip(ChipType chipType) async {
    _sendAction(<String, dynamic>{
      'type': 'DISCARD_CHIP',
      'chipType': chipType.wireValue,
    });
  }

  @override
  Future<void> exchangeChips({required ChipType from}) async {
    _sendAction(<String, dynamic>{
      'type': 'EXCHANGE_CHIPS',
      'from': from.wireValue,
    });
  }

  @override
  Future<void> nextRound() async {
    _sendAction(const <String, dynamic>{'type': 'NEXT_ROUND'});
  }

  @override
  Future<void> newGame() async {
    _sendAction(const <String, dynamic>{'type': 'NEW_GAME'});
  }

  @override
  Future<void> leaveRoom() async {
    if (_hasLeftRoom) {
      return;
    }
    _hasLeftRoom = true;
    _cancelReconnectTimer();

    if (_isConnected && _channel != null) {
      _sendRawMessage(const <String, dynamic>{'type': 'LEAVE_ROOM'});
    }

    _connectionGeneration += 1;
    _isConnected = false;
    _isConnecting = false;
    _roomState = null;

    await _teardownActiveSocket();
    if (!_disposed) {
      notifyListeners();
    }
  }

  @override
  void clearError() {
    if (_errorMessage != null) {
      _errorMessage = null;
      if (!_disposed) {
        notifyListeners();
      }
    }
  }

  @override
  void dispose() {
    if (_disposed) {
      return;
    }
    _disposed = true;
    _connectionGeneration += 1;
    _cancelReconnectTimer();
    _unregisterLifecycleObserver();
    unawaited(_teardownActiveSocket());
    super.dispose();
  }
}
