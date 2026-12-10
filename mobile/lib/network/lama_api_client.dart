import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;
import 'package:lama_mobile/models/lama_models.dart';

import 'server_config_store.dart';

/// Fehler bei HTTP-Aufrufen gegen das LAMA Cloudflare Worker Backend.
class LamaApiException implements Exception {
  final String message;
  final int? statusCode;

  const LamaApiException(this.message, {this.statusCode});

  @override
  String toString() => message;
}

/// HTTP- & WebSocket-URI-Client für das LAMA Cloudflare Worker Backend.
class LamaApiClient {
  final String baseUrl;
  final http.Client _httpClient;
  final bool _ownsClient;
  final Duration requestTimeout;

  LamaApiClient({
    required String baseUrl,
    http.Client? httpClient,
    this.requestTimeout = const Duration(seconds: 10),
  })  : baseUrl = ServerConfigStore.normalizeServerUrl(baseUrl),
        _httpClient = httpClient ?? http.Client(),
        _ownsClient = httpClient == null;

  /// Erstellt einen neuen Spielraum über `POST <baseUrl>/api/room/create` mit
  /// `{"variant": variant.wireValue}` und gibt den 4-stelligen `roomCode` zurück.
  Future<String> createRoom({
    GameVariant variant = GameVariant.classic,
  }) async {
    final uri = _buildHttpUri('/api/room/create');
    http.Response response;
    try {
      response = await _httpClient
          .post(
            uri,
            headers: const <String, String>{
              'Content-Type': 'application/json',
              'Accept': 'application/json',
            },
            body: jsonEncode(<String, dynamic>{
              'variant': variant.wireValue,
            }),
          )
          .timeout(requestTimeout);
    } on TimeoutException {
      throw LamaApiException(
        'Zeitüberschreitung bei der Verbindung zum Server ($baseUrl). '
        'Bitte prüfe deine Internetverbindung und die Server-Adresse.',
      );
    } on LamaApiException {
      rethrow;
    } catch (_) {
      throw LamaApiException(
        'Server unter $baseUrl konnte nicht erreicht werden. '
        'Bitte prüfe die Server-Einstellungen und deine Netzwerkverbindung.',
      );
    }

    final status = response.statusCode;
    if (status < 200 || status >= 300) {
      if (status == 404) {
        throw LamaApiException(
          'Raum-Endpunkt wurde auf dem Server nicht gefunden (HTTP 404). '
          'Bitte prüfe die Server-URL ($baseUrl).',
          statusCode: status,
        );
      }
      if (status == 429) {
        throw LamaApiException(
          'Zu viele Anfragen an den Server (HTTP 429). Bitte warte einen Moment.',
          statusCode: status,
        );
      }
      if (status >= 500) {
        throw LamaApiException(
          'Serverfehler beim Erstellen des Spielraums (HTTP $status). '
          'Bitte versuche es gleich erneut.',
          statusCode: status,
        );
      }
      throw LamaApiException(
        'Spielraum konnte nicht erstellt werden (HTTP $status).',
        statusCode: status,
      );
    }

    Map<String, dynamic> decoded;
    try {
      final raw = jsonDecode(utf8.decode(response.bodyBytes));
      if (raw is! Map) {
        throw const FormatException('Kein JSON-Objekt');
      }
      decoded = Map<String, dynamic>.from(raw);
    } catch (_) {
      throw const LamaApiException(
        'Ungültige Antwort vom Server erhalten (kein gültiges JSON).',
      );
    }

    final rawCode = decoded['roomCode'];
    if (rawCode is! String || rawCode.trim().isEmpty) {
      throw const LamaApiException(
        'Ungültige Server-Antwort: Kein Raum-Code erhalten.',
      );
    }

    return rawCode.trim().toUpperCase();
  }

  /// Prüft die Erreichbarkeit des Workers (`GET <baseUrl>/api/health`).
  Future<bool> checkHealth() async {
    final uri = _buildHttpUri('/api/health');
    try {
      final response = await _httpClient.get(uri).timeout(requestTimeout);
      return response.statusCode >= 200 && response.statusCode < 300;
    } catch (_) {
      return false;
    }
  }

  /// Baut die exakte WebSocket-URI kompatibel zu `useGameSocket.ts` und
  /// `worker/src/index.ts` (`/api/room/:code/ws?sessionId=...&playerName=...&roomCode=...&variant=...`),
  /// inklusive `http` -> `ws` und `https` -> `wss` Konvertierung.
  Uri buildWebSocketUri({
    required String roomCode,
    required String sessionId,
    required String playerName,
    required GameVariant variant,
  }) {
    final parsedBase = Uri.parse(baseUrl);
    final scheme = parsedBase.scheme.toLowerCase();
    final String wsScheme;
    if (scheme == 'https' || scheme == 'wss') {
      wsScheme = 'wss';
    } else if (scheme == 'http' || scheme == 'ws') {
      wsScheme = 'ws';
    } else {
      throw ArgumentError.value(
        baseUrl,
        'baseUrl',
        'Ungültiges URL-Schema für WebSocket-Verbindung: $scheme',
      );
    }

    final normalizedRoomCode = roomCode.trim().toUpperCase();
    final normalizedPlayerName =
        playerName.trim().isEmpty ? 'Spieler' : playerName.trim();
    final basePath = _normalizedBasePath(parsedBase.path);
    final wsPath =
        '$basePath/api/room/${Uri.encodeComponent(normalizedRoomCode)}/ws';

    return Uri(
      scheme: wsScheme,
      userInfo: parsedBase.userInfo.isEmpty ? null : parsedBase.userInfo,
      host: parsedBase.host,
      port: parsedBase.hasPort ? parsedBase.port : null,
      path: wsPath,
      queryParameters: <String, String>{
        'sessionId': sessionId,
        'playerName': normalizedPlayerName,
        'roomCode': normalizedRoomCode,
        'variant': variant.wireValue,
      },
    );
  }

  Uri _buildHttpUri(String endpointPath) {
    final parsedBase = Uri.parse(baseUrl);
    final basePath = _normalizedBasePath(parsedBase.path);
    return parsedBase.replace(
      path: '$basePath$endpointPath',
      query: null,
      fragment: null,
    );
  }

  String _normalizedBasePath(String rawPath) {
    if (rawPath.isEmpty || rawPath == '/') {
      return '';
    }
    var result = rawPath;
    while (result.endsWith('/')) {
      result = result.substring(0, result.length - 1);
    }
    return result;
  }

  /// Schließt den internen HTTP-Client, sofern er nicht von außen injiziert wurde.
  void close() {
    if (_ownsClient) {
      _httpClient.close();
    }
  }
}
