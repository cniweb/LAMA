/// Spielvarianten für L.A.M.A. (Klassik, Party Edition, Crazy Edition).
enum GameVariant {
  classic,
  party,
  crazy;

  String get wireValue {
    switch (this) {
      case GameVariant.classic:
        return 'classic';
      case GameVariant.party:
        return 'party';
      case GameVariant.crazy:
        return 'crazy';
    }
  }

  String get displayName {
    switch (this) {
      case GameVariant.classic:
        return 'Klassik';
      case GameVariant.party:
        return 'Party Edition';
      case GameVariant.crazy:
        return 'Crazy Edition';
    }
  }

  /// Party und Crazy Edition nutzen pinke 20er-Chips.
  bool get hasPinkChips =>
      this == GameVariant.party || this == GameVariant.crazy;

  static GameVariant fromWire(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'party':
        return GameVariant.party;
      case 'crazy':
        return GameVariant.crazy;
      case 'classic':
      default:
        return GameVariant.classic;
    }
  }
}

/// Alle 18 Kartentypen über Klassik, Party Edition und Crazy Edition hinweg.
enum CardValue {
  n1,
  n2,
  n3,
  n4,
  n5,
  n6,
  lama,
  plus1,
  plus2,
  plus3,
  plus4,
  plus5,
  plus6,
  pinkLama,
  goldenLama,
  skip,
  drawTwo,
  gift;

  /// Wire-Serialisierung kompatibel zu TypeScript `CardValue`:
  /// `1..6` als `int`, alle Sonder-/Plus-/Aktionskarten als `String`.
  Object toJson() {
    switch (this) {
      case CardValue.n1:
        return 1;
      case CardValue.n2:
        return 2;
      case CardValue.n3:
        return 3;
      case CardValue.n4:
        return 4;
      case CardValue.n5:
        return 5;
      case CardValue.n6:
        return 6;
      case CardValue.lama:
        return 'L';
      case CardValue.plus1:
        return '1+';
      case CardValue.plus2:
        return '2+';
      case CardValue.plus3:
        return '3+';
      case CardValue.plus4:
        return '4+';
      case CardValue.plus5:
        return '5+';
      case CardValue.plus6:
        return '6+';
      case CardValue.pinkLama:
        return 'PL';
      case CardValue.goldenLama:
        return 'GL';
      case CardValue.skip:
        return 'SK';
      case CardValue.drawTwo:
        return 'D2';
      case CardValue.gift:
        return 'GF';
    }
  }

  /// Deserialisiert `int` (`1..6`) sowie `String` (`'1'..'6'`, `'L'`, `'1+'..'6+'`,
  /// `'PL'`, `'GL'`, `'SK'`, `'D2'`, `'GF'`).
  static CardValue fromJson(Object? raw) {
    if (raw is int) {
      return _fromInt(raw);
    }
    if (raw is num && raw == raw.toInt()) {
      return _fromInt(raw.toInt());
    }
    if (raw is String) {
      final normalized = raw.trim().toUpperCase();
      switch (normalized) {
        case '1':
          return CardValue.n1;
        case '2':
          return CardValue.n2;
        case '3':
          return CardValue.n3;
        case '4':
          return CardValue.n4;
        case '5':
          return CardValue.n5;
        case '6':
          return CardValue.n6;
        case 'L':
          return CardValue.lama;
        case '1+':
          return CardValue.plus1;
        case '2+':
          return CardValue.plus2;
        case '3+':
          return CardValue.plus3;
        case '4+':
          return CardValue.plus4;
        case '5+':
          return CardValue.plus5;
        case '6+':
          return CardValue.plus6;
        case 'PL':
          return CardValue.pinkLama;
        case 'GL':
          return CardValue.goldenLama;
        case 'SK':
          return CardValue.skip;
        case 'D2':
          return CardValue.drawTwo;
        case 'GF':
          return CardValue.gift;
      }
    }
    throw FormatException('Ungültiger CardValue: $raw');
  }

  static CardValue _fromInt(int value) {
    switch (value) {
      case 1:
        return CardValue.n1;
      case 2:
        return CardValue.n2;
      case 3:
        return CardValue.n3;
      case 4:
        return CardValue.n4;
      case 5:
        return CardValue.n5;
      case 6:
        return CardValue.n6;
      default:
        throw FormatException('Ungültiger numerischer CardValue: $value');
    }
  }

  bool get isPlusCard {
    switch (this) {
      case CardValue.plus1:
      case CardValue.plus2:
      case CardValue.plus3:
      case CardValue.plus4:
      case CardValue.plus5:
      case CardValue.plus6:
        return true;
      default:
        return false;
    }
  }

  /// Zahllose Crazy-Aktionskarten (Skip, Draw-Two, Gift).
  bool get isActionCard =>
      this == CardValue.skip ||
      this == CardValue.drawTwo ||
      this == CardValue.gift;

  /// Gehört zur Lama-Wertungsgruppe (L, PL, GL)?
  bool get isLlamaGroup =>
      this == CardValue.lama ||
      this == CardValue.pinkLama ||
      this == CardValue.goldenLama;

  bool get isLama => this == CardValue.lama;
  bool get isPinkLama => this == CardValue.pinkLama;
  bool get isGoldenLama => this == CardValue.goldenLama;
  bool get isSkip => this == CardValue.skip;
  bool get isDrawTwo => this == CardValue.drawTwo;
  bool get isGift => this == CardValue.gift;

  /// Basis-Zahlenwert `1..6` für normale Zahlenkarten und Pluskarten, sonst `null`.
  int? get baseNumber {
    switch (this) {
      case CardValue.n1:
      case CardValue.plus1:
        return 1;
      case CardValue.n2:
      case CardValue.plus2:
        return 2;
      case CardValue.n3:
      case CardValue.plus3:
        return 3;
      case CardValue.n4:
      case CardValue.plus4:
        return 4;
      case CardValue.n5:
      case CardValue.plus5:
        return 5;
      case CardValue.n6:
      case CardValue.plus6:
        return 6;
      case CardValue.lama:
      case CardValue.pinkLama:
      case CardValue.goldenLama:
      case CardValue.skip:
      case CardValue.drawTwo:
      case CardValue.gift:
        return null;
    }
  }

  /// Einzel-Minuspunktwert der Karte (GL=30, PL=20, L=10, 1..6, Aktionskarten=0).
  int get penaltyPoints {
    switch (this) {
      case CardValue.n1:
      case CardValue.plus1:
        return 1;
      case CardValue.n2:
      case CardValue.plus2:
        return 2;
      case CardValue.n3:
      case CardValue.plus3:
        return 3;
      case CardValue.n4:
      case CardValue.plus4:
        return 4;
      case CardValue.n5:
      case CardValue.plus5:
        return 5;
      case CardValue.n6:
      case CardValue.plus6:
        return 6;
      case CardValue.lama:
        return 10;
      case CardValue.pinkLama:
        return 20;
      case CardValue.goldenLama:
        return 30;
      case CardValue.skip:
      case CardValue.drawTwo:
      case CardValue.gift:
        return 0;
    }
  }

  /// Kompaktes Kurzlabel für Kartenanzeige, Badges und Barrierefreiheit.
  String get shortLabel {
    switch (this) {
      case CardValue.n1:
        return '1';
      case CardValue.n2:
        return '2';
      case CardValue.n3:
        return '3';
      case CardValue.n4:
        return '4';
      case CardValue.n5:
        return '5';
      case CardValue.n6:
        return '6';
      case CardValue.lama:
        return 'LAMA';
      case CardValue.plus1:
        return '1+';
      case CardValue.plus2:
        return '2+';
      case CardValue.plus3:
        return '3+';
      case CardValue.plus4:
        return '4+';
      case CardValue.plus5:
        return '5+';
      case CardValue.plus6:
        return '6+';
      case CardValue.pinkLama:
        return 'PINK';
      case CardValue.goldenLama:
        return 'GOLD';
      case CardValue.skip:
        return 'SKIP';
      case CardValue.drawTwo:
        return '+2';
      case CardValue.gift:
        return 'GIFT';
    }
  }
}

/// Chip-Farben: Weiß (1 Punkt), Schwarz (10 Punkte), Pink (20 Punkte).
enum ChipType {
  white,
  black,
  pink;

  String get wireValue {
    switch (this) {
      case ChipType.white:
        return 'white';
      case ChipType.black:
        return 'black';
      case ChipType.pink:
        return 'pink';
    }
  }

  int get points {
    switch (this) {
      case ChipType.white:
        return 1;
      case ChipType.black:
        return 10;
      case ChipType.pink:
        return 20;
    }
  }

  static ChipType fromWire(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'white':
        return ChipType.white;
      case 'black':
        return ChipType.black;
      case 'pink':
        return ChipType.pink;
      default:
        throw FormatException('Ungültiger ChipType: $value');
    }
  }
}

/// Chip-Bestand eines Spielers (1er weiß, 10er schwarz, 20er pink).
class ChipCount {
  final int white;
  final int black;
  final int pink;

  const ChipCount({
    this.white = 0,
    this.black = 0,
    this.pink = 0,
  });

  int get totalPoints => white + black * 10 + pink * 20;

  bool get hasAny => white > 0 || black > 0 || pink > 0;

  ChipCount copyWith({
    int? white,
    int? black,
    int? pink,
  }) {
    return ChipCount(
      white: white ?? this.white,
      black: black ?? this.black,
      pink: pink ?? this.pink,
    );
  }

  factory ChipCount.fromJson(Map<String, dynamic> json) {
    return ChipCount(
      white: (json['white'] as num?)?.toInt() ?? 0,
      black: (json['black'] as num?)?.toInt() ?? 0,
      pink: (json['pink'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'white': white,
      'black': black,
      'pink': pink,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is ChipCount &&
            other.white == white &&
            other.black == black &&
            other.pink == pink);
  }

  @override
  int get hashCode => Object.hash(white, black, pink);

  @override
  String toString() =>
      'ChipCount(white: $white, black: $black, pink: $pink)';
}

/// Spielerstatus innerhalb eines Durchgangs.
enum PlayerStatus {
  active,
  folded,
  disconnected;

  String get wireValue {
    switch (this) {
      case PlayerStatus.active:
        return 'ACTIVE';
      case PlayerStatus.folded:
        return 'FOLDED';
      case PlayerStatus.disconnected:
        return 'DISCONNECTED';
    }
  }

  static PlayerStatus fromWire(String? value) {
    switch (value?.trim().toUpperCase()) {
      case 'FOLDED':
        return PlayerStatus.folded;
      case 'DISCONNECTED':
        return PlayerStatus.disconnected;
      case 'ACTIVE':
      default:
        return PlayerStatus.active;
    }
  }
}

/// Phase eines Spielraums.
enum GamePhase {
  lobby,
  inRound,
  roundSummary,
  gameOver;

  String get wireValue {
    switch (this) {
      case GamePhase.lobby:
        return 'LOBBY';
      case GamePhase.inRound:
        return 'IN_ROUND';
      case GamePhase.roundSummary:
        return 'ROUND_SUMMARY';
      case GamePhase.gameOver:
        return 'GAME_OVER';
    }
  }

  static GamePhase fromWire(String? value) {
    switch (value?.trim().toUpperCase()) {
      case 'IN_ROUND':
        return GamePhase.inRound;
      case 'ROUND_SUMMARY':
        return GamePhase.roundSummary;
      case 'GAME_OVER':
        return GamePhase.gameOver;
      case 'LOBBY':
      default:
        return GamePhase.lobby;
    }
  }
}

/// Tonfall einer In-App-Spielbenachrichtigung.
enum NotificationTone {
  info,
  success,
  alert;

  String get wireValue {
    switch (this) {
      case NotificationTone.info:
        return 'info';
      case NotificationTone.success:
        return 'success';
      case NotificationTone.alert:
        return 'alert';
    }
  }

  static NotificationTone fromWire(String? value) {
    switch (value?.trim().toLowerCase()) {
      case 'success':
        return NotificationTone.success;
      case 'alert':
        return NotificationTone.alert;
      case 'info':
      default:
        return NotificationTone.info;
    }
  }
}

/// Spielbenachrichtigung (z. B. Rundenstart, Ausstieg, Bonus-Chip-Abgabe).
class GameNotification {
  final String text;
  final NotificationTone tone;
  final DateTime timestamp;

  GameNotification({
    required this.text,
    this.tone = NotificationTone.info,
    DateTime? timestamp,
  }) : timestamp = timestamp ?? DateTime.now();

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is GameNotification &&
            other.text == text &&
            other.tone == tone &&
            other.timestamp == timestamp);
  }

  @override
  int get hashCode => Object.hash(text, tone, timestamp);
}
