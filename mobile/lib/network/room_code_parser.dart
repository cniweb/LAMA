final RegExp _plainRoomCodePattern = RegExp(r'^[A-Za-z0-9]{4}$');
final RegExp _embeddedUriPattern = RegExp(
  r'(?:lama|https?)://[^\s<>"]+',
  caseSensitive: false,
);

/// Extrahiert einen gültigen 4-stelligen Großbuchstaben-Raum-Code aus
/// Benutzereingaben:
/// - Direkter Code (`abcd`, `ABCD`, `a2b9`)
/// - Web-Einladungslink (`https://.../?room=ABCD` oder `?code=ABCD`)
/// - Deep-Link (`lama://room/ABCD`, `lama://room?code=ABCD`, `lama://room?room=ABCD`)
/// - Kompletter Einladungstext mit eingebetteter URL
///
/// Gibt `null` zurück, wenn kein gültiger 4-stelliger Raum-Code gefunden wird.
String? parseRoomCodeFromInput(String rawInput) {
  final trimmed = rawInput.trim();
  if (trimmed.isEmpty) {
    return null;
  }

  // 1. Direkter 4-stelliger alphanumerischer Raum-Code
  if (_plainRoomCodePattern.hasMatch(trimmed)) {
    return trimmed.toUpperCase();
  }

  // 2. Eingebettete URL (z. B. aus einem kopierten Einladungs-/Share-Text)
  final embeddedMatches = _embeddedUriPattern.allMatches(trimmed);
  for (final match in embeddedMatches) {
    final candidateUrl = _stripTrailingPunctuation(match.group(0)!);
    final extracted = _extractRoomCodeFromUriString(candidateUrl);
    if (extracted != null) {
      return extracted;
    }
  }

  // 3. Direkter URI-String (inkl. relativer Pfade / Query-Strings wie `?room=ABCD`)
  if (trimmed.contains('://') ||
      trimmed.contains('?') ||
      trimmed.contains('/')) {
    final extracted = _extractRoomCodeFromUriString(trimmed);
    if (extracted != null) {
      return extracted;
    }
  }

  return null;
}

String _stripTrailingPunctuation(String value) {
  var result = value;
  while (result.isNotEmpty) {
    final lastChar = result[result.length - 1];
    if (lastChar == '.' ||
        lastChar == ',' ||
        lastChar == ';' ||
        lastChar == ')' ||
        lastChar == ']' ||
        lastChar == '!') {
      result = result.substring(0, result.length - 1);
    } else {
      break;
    }
  }
  return result;
}

String? _extractRoomCodeFromUriString(String rawUri) {
  final uri = Uri.tryParse(rawUri);
  if (uri == null) {
    return null;
  }

  // a) Query-Parameter (`?room=ABCD` oder `?code=ABCD` oder `?roomCode=ABCD`)
  final fromQuery = _extractFromQueryParameters(uri.queryParametersAll);
  if (fromQuery != null) {
    return fromQuery;
  }

  final scheme = uri.scheme.toLowerCase();

  // b) Custom Deep-Link `lama://room/ABCD` oder `lama://ABCD`
  if (scheme == 'lama') {
    final host = uri.host.trim();
    final nonEmptySegments =
        uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();

    if (host.toLowerCase() == 'room' && nonEmptySegments.length == 1) {
      final candidate = nonEmptySegments.first.trim();
      if (_plainRoomCodePattern.hasMatch(candidate)) {
        return candidate.toUpperCase();
      }
    } else if (nonEmptySegments.isEmpty &&
        host.toLowerCase() != 'room' &&
        _plainRoomCodePattern.hasMatch(host)) {
      return host.toUpperCase();
    }
  }

  // c) Web- oder Deep-Link-Pfad `/room/ABCD`
  final segments = uri.pathSegments.where((s) => s.trim().isNotEmpty).toList();
  for (var i = 0; i < segments.length - 1; i++) {
    final prefix = segments[i].toLowerCase();
    if (prefix == 'room' || prefix == 'rooms' || prefix == 'r') {
      final next = segments[i + 1].trim();
      if (i + 1 == segments.length - 1 &&
          _plainRoomCodePattern.hasMatch(next)) {
        return next.toUpperCase();
      }
    }
  }

  // d) Fragment-Query (z. B. SPA-Hash-Links `https://.../#/?room=ABCD`)
  if (uri.fragment.isNotEmpty) {
    final qIndex = uri.fragment.indexOf('?');
    if (qIndex != -1 && qIndex + 1 < uri.fragment.length) {
      final fragmentUri = Uri.tryParse('https://placeholder/${uri.fragment}');
      if (fragmentUri != null) {
        final fromFragment =
            _extractFromQueryParameters(fragmentUri.queryParametersAll);
        if (fromFragment != null) {
          return fromFragment;
        }
      }
    }
  }

  return null;
}

String? _extractFromQueryParameters(Map<String, List<String>> params) {
  for (final entry in params.entries) {
    final key = entry.key.trim().toLowerCase();
    if (key == 'room' || key == 'code' || key == 'roomcode') {
      for (final rawValue in entry.value) {
        final value = rawValue.trim();
        if (_plainRoomCodePattern.hasMatch(value)) {
          return value.toUpperCase();
        }
      }
    }
  }
  return null;
}
