import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

/// Vordefiniertes Server-Profil für schnelle Auswahl in den Einstellungen
/// (Cloudflare Production, Android-Emulator, iOS-Simulator / Desktop).
class ServerPreset {
  final String label;
  final String url;
  final String description;

  const ServerPreset({
    required this.label,
    required this.url,
    this.description = '',
  });

  String get name => label;
  String get subtitle => description;

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ServerPreset &&
            other.label == label &&
            other.url == url &&
            other.description == description);
  }

  @override
  int get hashCode => Object.hash(label, url, description);
}

const List<ServerPreset> _defaultServerPresets = <ServerPreset>[
  ServerPreset(
    label: 'Cloudflare Worker (Produktion)',
    url: 'https://lama.haeussler.name',
    description: 'Öffentlicher LAMA-Online-Server über Cloudflare Workers',
  ),
  ServerPreset(
    label: 'Android-Emulator (Lokal)',
    url: 'http://10.0.2.2:8787',
    description: 'Lokaler wrangler dev Server vom Android-Emulator aus',
  ),
  ServerPreset(
    label: 'iOS-Simulator / Desktop (Lokal)',
    url: 'http://localhost:8787',
    description: 'Lokaler wrangler dev Server auf localhost:8787',
  ),
];

/// Liste der Standard-Server-Presets für Produktion & lokale Entwicklung.
const List<ServerPreset> serverPresets = _defaultServerPresets;

/// Persistenter Speicher für Server-URL, kryptographisch zufällige `sessionId`
/// (Session-Resilienz analog zu `localStorage` im Web-Frontend, vgl. `AGENTS.md` §3.3)
/// und den gespeicherten Spielernamen.
class ServerConfigStore {
  static const String serverBaseUrlPrefKey = 'lama_server_base_url';
  static const String sessionIdPrefKey = 'lama_session_id';
  static const String playerNamePrefKey = 'lama_player_name';

  /// Vordefinierte Server-Presets (Produktion, Android-Emulator, iOS-Simulator).
  static const List<ServerPreset> serverPresets = _defaultServerPresets;

  /// Alias auf [serverPresets].
  static const List<ServerPreset> presets = _defaultServerPresets;

  final SharedPreferences _prefs;
  late final String _sessionId;

  ServerConfigStore._(this._prefs, this._sessionId);

  /// Lädt die Konfiguration aus `SharedPreferences` und erzeugt beim allerersten
  /// App-Start eine kryptographisch sichere UUID v4 als persistente `sessionId`.
  static Future<ServerConfigStore> load({SharedPreferences? prefs}) async {
    final resolvedPrefs = prefs ?? await SharedPreferences.getInstance();
    var existingSessionId = resolvedPrefs.getString(sessionIdPrefKey)?.trim();
    if (existingSessionId == null || existingSessionId.isEmpty) {
      existingSessionId = generateUuidV4();
      await resolvedPrefs.setString(sessionIdPrefKey, existingSessionId);
    }
    return ServerConfigStore._(resolvedPrefs, existingSessionId);
  }

  /// Liefert die Standard-Server-Basis-URL (ohne abschließenden Schrägstrich):
  /// - Falls `--dart-define=LAMA_SERVER_URL=...` gesetzt ist, wird diese genutzt.
  /// - Standardmäßig die Cloudflare-Worker-Produktions-URL (`https://lama.haeussler.name`),
  ///   während lokale `wrangler dev`-Ziele (`http://10.0.2.2:8787` für Android-Emulator
  ///   und `http://localhost:8787` für iOS-Simulator/Desktop) über [serverPresets]
  ///   bereitstehen.
  static String defaultServerBaseUrl() {
    const envUrl = String.fromEnvironment('LAMA_SERVER_URL');
    if (envUrl.isNotEmpty) {
      return normalizeServerUrl(envUrl);
    }
    return 'https://lama.haeussler.name';
  }

  /// Normalisiert eine Server-Basis-URL (entfernt Whitespace & Trailing-Slashes,
  /// ergänzt fehlendes Schema sinnvoll).
  static String normalizeServerUrl(String url) {
    var cleaned = url.trim();
    if (cleaned.isEmpty) {
      return defaultServerBaseUrl();
    }

    if (!cleaned.contains('://')) {
      final lower = cleaned.toLowerCase();
      final isLocalHost = lower.startsWith('localhost') ||
          lower.startsWith('127.') ||
          lower.startsWith('10.') ||
          lower.startsWith('192.168.') ||
          lower.startsWith('172.');
      cleaned = isLocalHost ? 'http://$cleaned' : 'https://$cleaned';
    }

    while (cleaned.endsWith('/')) {
      cleaned = cleaned.substring(0, cleaned.length - 1);
    }
    return cleaned;
  }

  /// Erzeugt eine RFC-4122-konforme, kryptographisch zufällige UUID v4.
  static String generateUuidV4([Random? random]) {
    final rng = random ?? _createSecureRandom();
    final bytes = List<int>.generate(16, (_) => rng.nextInt(256));

    // Version 4 (0100xxxx) & RFC 4122 Variante (10xxxxxx)
    bytes[6] = (bytes[6] & 0x0f) | 0x40;
    bytes[8] = (bytes[8] & 0x3f) | 0x80;

    final hex =
        bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
    return '${hex.substring(0, 8)}-'
        '${hex.substring(8, 12)}-'
        '${hex.substring(12, 16)}-'
        '${hex.substring(16, 20)}-'
        '${hex.substring(20, 32)}';
  }

  static Random _createSecureRandom() {
    try {
      return Random.secure();
    } catch (_) {
      return Random();
    }
  }

  /// Aktuell konfigurierte Server-Basis-URL (normalisiert ohne Trailing-Slash).
  String get serverBaseUrl {
    final stored = _prefs.getString(serverBaseUrlPrefKey);
    if (stored == null || stored.trim().isEmpty) {
      return defaultServerBaseUrl();
    }
    return normalizeServerUrl(stored);
  }

  /// Speichert eine neue Server-Basis-URL (normalisiert abschließende Slashes).
  /// Wird ein leerer String übergeben, wird auf die Standard-URL zurückgesetzt.
  Future<void> setServerBaseUrl(String url) async {
    final trimmed = url.trim();
    if (trimmed.isEmpty) {
      await _prefs.remove(serverBaseUrlPrefKey);
      return;
    }
    final normalized = normalizeServerUrl(trimmed);
    await _prefs.setString(serverBaseUrlPrefKey, normalized);
  }

  /// Setzt die Server-URL auf den Standardwert zurück.
  Future<void> resetServerBaseUrl() async {
    await _prefs.remove(serverBaseUrlPrefKey);
  }

  /// Persistente Spieler-Session-ID (UUID v4) für automatische Wiederverbindung.
  String get sessionId => _sessionId;

  /// Zuletzt verwendeter Spielername (oder leerer String).
  String get playerName => _prefs.getString(playerNamePrefKey) ?? '';

  /// Speichert den Spielernamen (getrimmt).
  Future<void> setPlayerName(String name) async {
    await _prefs.setString(playerNamePrefKey, name.trim());
  }
}
