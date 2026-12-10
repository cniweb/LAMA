import 'enums_and_chips.dart';

const Object _unset = Object();

/// Regel- oder Validierungsfehler der LAMA-Spielengine.
class LamaGameException implements Exception {
  final String message;

  const LamaGameException(this.message);

  @override
  String toString() => message;
}

/// Rundenabrechnung eines einzelnen Spielers.
class RoundPlayerScore {
  final String playerId;
  final String playerName;
  final List<CardValue> cards;
  final int uniquePoints;
  final ChipCount chipsAdded;
  final int totalScoreAfterRound;
  final ChipType? bonusChipReturned;

  const RoundPlayerScore({
    required this.playerId,
    required this.playerName,
    required this.cards,
    required this.uniquePoints,
    required this.chipsAdded,
    required this.totalScoreAfterRound,
    this.bonusChipReturned,
  });

  RoundPlayerScore copyWith({
    String? playerId,
    String? playerName,
    List<CardValue>? cards,
    int? uniquePoints,
    ChipCount? chipsAdded,
    int? totalScoreAfterRound,
    Object? bonusChipReturned = _unset,
  }) {
    return RoundPlayerScore(
      playerId: playerId ?? this.playerId,
      playerName: playerName ?? this.playerName,
      cards: cards ?? this.cards,
      uniquePoints: uniquePoints ?? this.uniquePoints,
      chipsAdded: chipsAdded ?? this.chipsAdded,
      totalScoreAfterRound: totalScoreAfterRound ?? this.totalScoreAfterRound,
      bonusChipReturned: identical(bonusChipReturned, _unset)
          ? this.bonusChipReturned
          : bonusChipReturned as ChipType?,
    );
  }

  factory RoundPlayerScore.fromJson(Map<String, dynamic> json) {
    final rawCards = (json['cards'] as List<dynamic>?) ?? const <dynamic>[];
    final rawChips = json['chipsAdded'];
    final rawBonus = json['bonusChipReturned'];
    return RoundPlayerScore(
      playerId: json['playerId'] as String? ?? '',
      playerName: json['playerName'] as String? ?? '',
      cards: List<CardValue>.unmodifiable(
        rawCards.map(CardValue.fromJson),
      ),
      uniquePoints: (json['uniquePoints'] as num?)?.toInt() ?? 0,
      chipsAdded: rawChips is Map<String, dynamic>
          ? ChipCount.fromJson(rawChips)
          : rawChips is Map
              ? ChipCount.fromJson(Map<String, dynamic>.from(rawChips))
              : const ChipCount(),
      totalScoreAfterRound:
          (json['totalScoreAfterRound'] as num?)?.toInt() ?? 0,
      bonusChipReturned:
          rawBonus is String ? ChipType.fromWire(rawBonus) : null,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'playerId': playerId,
      'playerName': playerName,
      'cards': cards.map((c) => c.toJson()).toList(),
      'uniquePoints': uniquePoints,
      'chipsAdded': chipsAdded.toJson(),
      'totalScoreAfterRound': totalScoreAfterRound,
      if (bonusChipReturned != null)
        'bonusChipReturned': bonusChipReturned!.wireValue,
    };
  }
}

/// Eigene Spieler-Sicht (inkl. sortierter Handkarten und erlaubter Aktionen).
class MyPlayerView {
  final String id;
  final String name;
  final ChipCount chips;
  final int totalScore;
  final List<CardValue> hand;
  final PlayerStatus status;
  final bool isTurn;
  final List<CardValue> validPlays;
  final bool canDraw;
  final bool canFold;

  const MyPlayerView({
    required this.id,
    required this.name,
    required this.chips,
    required this.totalScore,
    required this.hand,
    required this.status,
    required this.isTurn,
    required this.validPlays,
    required this.canDraw,
    required this.canFold,
  });

  factory MyPlayerView.fromJson(Map<String, dynamic> json) {
    final rawHand = (json['hand'] as List<dynamic>?) ?? const <dynamic>[];
    final rawValidPlays =
        (json['validPlays'] as List<dynamic>?) ?? const <dynamic>[];
    final rawChips = json['chips'];
    return MyPlayerView(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      chips: rawChips is Map<String, dynamic>
          ? ChipCount.fromJson(rawChips)
          : rawChips is Map
              ? ChipCount.fromJson(Map<String, dynamic>.from(rawChips))
              : const ChipCount(),
      totalScore: (json['totalScore'] as num?)?.toInt() ?? 0,
      hand: List<CardValue>.unmodifiable(rawHand.map(CardValue.fromJson)),
      status: PlayerStatus.fromWire(json['status'] as String?),
      isTurn: json['isTurn'] as bool? ?? false,
      validPlays: List<CardValue>.unmodifiable(
        rawValidPlays.map(CardValue.fromJson),
      ),
      canDraw: json['canDraw'] as bool? ?? false,
      canFold: json['canFold'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'chips': chips.toJson(),
      'totalScore': totalScore,
      'hand': hand.map((c) => c.toJson()).toList(),
      'status': status.wireValue,
      'isTurn': isTurn,
      'validPlays': validPlays.map((c) => c.toJson()).toList(),
      'canDraw': canDraw,
      'canFold': canFold,
    };
  }
}

/// Maskierte Gegner-Sicht (Anti-Cheat: nur Kartenanzahl, niemals Handkarten).
class ClientOpponentView {
  final String id;
  final String name;
  final ChipCount chips;
  final int totalScore;
  final int cardCount;
  final PlayerStatus status;
  final bool connected;
  final bool isTurn;

  const ClientOpponentView({
    required this.id,
    required this.name,
    required this.chips,
    required this.totalScore,
    required this.cardCount,
    required this.status,
    required this.connected,
    required this.isTurn,
  });

  factory ClientOpponentView.fromJson(Map<String, dynamic> json) {
    final rawChips = json['chips'];
    return ClientOpponentView(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '',
      chips: rawChips is Map<String, dynamic>
          ? ChipCount.fromJson(rawChips)
          : rawChips is Map
              ? ChipCount.fromJson(Map<String, dynamic>.from(rawChips))
              : const ChipCount(),
      totalScore: (json['totalScore'] as num?)?.toInt() ?? 0,
      cardCount: (json['cardCount'] as num?)?.toInt() ?? 0,
      status: PlayerStatus.fromWire(json['status'] as String?),
      connected: json['connected'] as bool? ?? true,
      isTurn: json['isTurn'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'chips': chips.toJson(),
      'totalScore': totalScore,
      'cardCount': cardCount,
      'status': status.wireValue,
      'connected': connected,
      'isTurn': isTurn,
    };
  }
}

/// Sieger-Information am Spielende (`GAME_OVER`).
class WinnerInfo {
  final String id;
  final String name;
  final int score;

  const WinnerInfo({
    required this.id,
    required this.name,
    required this.score,
  });

  factory WinnerInfo.fromJson(Map<String, dynamic> json) {
    return WinnerInfo(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? 'Unbekannt',
      score: (json['score'] as num?)?.toInt() ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'score': score,
    };
  }

  @override
  bool operator ==(Object other) {
    return identical(this, other) ||
        (other is WinnerInfo &&
            other.id == id &&
            other.name == name &&
            other.score == score);
  }

  @override
  int get hashCode => Object.hash(id, name, score);
}

/// Gefilterte Client-Sicht eines Spielraums (`STATE_UPDATE`-Payload).
class ClientRoomView {
  final String roomCode;
  final String hostId;
  final GameVariant variant;
  final bool isHost;
  final GamePhase phase;
  final int roundNumber;
  final MyPlayerView myPlayer;
  final List<ClientOpponentView> opponents;
  final CardValue? topDiscardCard;
  final int discardPileCount;
  final int drawPileCount;
  final bool isSoloEndspurt;
  final List<CardValue>? soloDiscardedValues;
  final String? pendingChipDiscardPlayerId;
  final List<RoundPlayerScore>? lastRoundSummary;
  final List<WinnerInfo>? winners;

  const ClientRoomView({
    required this.roomCode,
    required this.hostId,
    required this.variant,
    required this.isHost,
    required this.phase,
    required this.roundNumber,
    required this.myPlayer,
    required this.opponents,
    this.topDiscardCard,
    required this.discardPileCount,
    required this.drawPileCount,
    required this.isSoloEndspurt,
    this.soloDiscardedValues,
    this.pendingChipDiscardPlayerId,
    this.lastRoundSummary,
    this.winners,
  });

  factory ClientRoomView.fromJson(Map<String, dynamic> json) {
    final rawMyPlayer = json['myPlayer'];
    final rawOpponents =
        (json['opponents'] as List<dynamic>?) ?? const <dynamic>[];
    final rawTopDiscard = json['topDiscardCard'];
    final rawSoloValues = json['soloDiscardedValues'] as List<dynamic>?;
    final rawSummary = json['lastRoundSummary'] as List<dynamic>?;
    final rawWinners = json['winners'] as List<dynamic>?;

    return ClientRoomView(
      roomCode: json['roomCode'] as String? ?? '',
      hostId: json['hostId'] as String? ?? '',
      variant: GameVariant.fromWire(json['variant'] as String?),
      isHost: json['isHost'] as bool? ?? false,
      phase: GamePhase.fromWire(json['phase'] as String?),
      roundNumber: (json['roundNumber'] as num?)?.toInt() ?? 0,
      myPlayer: rawMyPlayer is Map<String, dynamic>
          ? MyPlayerView.fromJson(rawMyPlayer)
          : MyPlayerView.fromJson(
              Map<String, dynamic>.from(rawMyPlayer as Map),
            ),
      opponents: List<ClientOpponentView>.unmodifiable(
        rawOpponents.map(
          (item) => item is Map<String, dynamic>
              ? ClientOpponentView.fromJson(item)
              : ClientOpponentView.fromJson(
                  Map<String, dynamic>.from(item as Map),
                ),
        ),
      ),
      topDiscardCard:
          rawTopDiscard != null ? CardValue.fromJson(rawTopDiscard) : null,
      discardPileCount: (json['discardPileCount'] as num?)?.toInt() ?? 0,
      drawPileCount: (json['drawPileCount'] as num?)?.toInt() ?? 0,
      isSoloEndspurt: json['isSoloEndspurt'] as bool? ?? false,
      soloDiscardedValues: rawSoloValues != null
          ? List<CardValue>.unmodifiable(
              rawSoloValues.map(CardValue.fromJson),
            )
          : null,
      pendingChipDiscardPlayerId:
          json['pendingChipDiscardPlayerId'] as String?,
      lastRoundSummary: rawSummary != null
          ? List<RoundPlayerScore>.unmodifiable(
              rawSummary.map(
                (item) => item is Map<String, dynamic>
                    ? RoundPlayerScore.fromJson(item)
                    : RoundPlayerScore.fromJson(
                        Map<String, dynamic>.from(item as Map),
                      ),
              ),
            )
          : null,
      winners: rawWinners != null
          ? List<WinnerInfo>.unmodifiable(
              rawWinners.map(
                (item) => item is Map<String, dynamic>
                    ? WinnerInfo.fromJson(item)
                    : WinnerInfo.fromJson(
                        Map<String, dynamic>.from(item as Map),
                      ),
              ),
            )
          : null,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'roomCode': roomCode,
      'hostId': hostId,
      'variant': variant.wireValue,
      'isHost': isHost,
      'phase': phase.wireValue,
      'roundNumber': roundNumber,
      'myPlayer': myPlayer.toJson(),
      'opponents': opponents.map((o) => o.toJson()).toList(),
      'topDiscardCard': topDiscardCard?.toJson(),
      'discardPileCount': discardPileCount,
      'drawPileCount': drawPileCount,
      'isSoloEndspurt': isSoloEndspurt,
      'soloDiscardedValues':
          soloDiscardedValues?.map((c) => c.toJson()).toList(),
      'pendingChipDiscardPlayerId': pendingChipDiscardPlayerId,
      'lastRoundSummary': lastRoundSummary?.map((s) => s.toJson()).toList(),
      'winners': winners?.map((w) => w.toJson()).toList(),
    };
  }
}

/// Vollständiger autoritativer Spielerzustand der Engine.
class Player {
  final String id;
  final String name;
  final ChipCount chips;
  final int totalScore;
  final List<CardValue> hand;
  final List<CardValue> foldedHand;
  final PlayerStatus status;
  final bool connected;

  const Player({
    required this.id,
    required this.name,
    this.chips = const ChipCount(),
    this.totalScore = 0,
    this.hand = const <CardValue>[],
    this.foldedHand = const <CardValue>[],
    this.status = PlayerStatus.active,
    this.connected = true,
  });

  Player copyWith({
    String? id,
    String? name,
    ChipCount? chips,
    int? totalScore,
    List<CardValue>? hand,
    List<CardValue>? foldedHand,
    PlayerStatus? status,
    bool? connected,
  }) {
    return Player(
      id: id ?? this.id,
      name: name ?? this.name,
      chips: chips ?? this.chips,
      totalScore: totalScore ?? this.totalScore,
      hand: hand ?? this.hand,
      foldedHand: foldedHand ?? this.foldedHand,
      status: status ?? this.status,
      connected: connected ?? this.connected,
    );
  }
}

/// Vollständiger autoritativer Raum-/Spielzustand der Engine.
class GameState {
  final String roomCode;
  final String hostId;
  final GameVariant variant;
  final GamePhase phase;
  final int roundNumber;
  final Map<String, Player> players;
  final List<String> playerOrder;
  final int turnIndex;
  final List<CardValue> drawPile;
  final List<CardValue> discardPile;
  final String? lastRoundFinisherId;
  final String? firstRoundExiterId;
  final List<CardValue>? soloDiscardedValues;
  final String? pendingChipDiscardPlayerId;
  final List<RoundPlayerScore>? lastRoundSummary;
  final List<String>? winners;

  const GameState({
    required this.roomCode,
    required this.hostId,
    this.variant = GameVariant.classic,
    this.phase = GamePhase.lobby,
    this.roundNumber = 0,
    this.players = const <String, Player>{},
    this.playerOrder = const <String>[],
    this.turnIndex = 0,
    this.drawPile = const <CardValue>[],
    this.discardPile = const <CardValue>[],
    this.lastRoundFinisherId,
    this.firstRoundExiterId,
    this.soloDiscardedValues,
    this.pendingChipDiscardPlayerId,
    this.lastRoundSummary,
    this.winners,
  });

  GameState copyWith({
    String? roomCode,
    String? hostId,
    GameVariant? variant,
    GamePhase? phase,
    int? roundNumber,
    Map<String, Player>? players,
    List<String>? playerOrder,
    int? turnIndex,
    List<CardValue>? drawPile,
    List<CardValue>? discardPile,
    Object? lastRoundFinisherId = _unset,
    Object? firstRoundExiterId = _unset,
    Object? soloDiscardedValues = _unset,
    Object? pendingChipDiscardPlayerId = _unset,
    Object? lastRoundSummary = _unset,
    Object? winners = _unset,
  }) {
    return GameState(
      roomCode: roomCode ?? this.roomCode,
      hostId: hostId ?? this.hostId,
      variant: variant ?? this.variant,
      phase: phase ?? this.phase,
      roundNumber: roundNumber ?? this.roundNumber,
      players: players ?? this.players,
      playerOrder: playerOrder ?? this.playerOrder,
      turnIndex: turnIndex ?? this.turnIndex,
      drawPile: drawPile ?? this.drawPile,
      discardPile: discardPile ?? this.discardPile,
      lastRoundFinisherId: identical(lastRoundFinisherId, _unset)
          ? this.lastRoundFinisherId
          : lastRoundFinisherId as String?,
      firstRoundExiterId: identical(firstRoundExiterId, _unset)
          ? this.firstRoundExiterId
          : firstRoundExiterId as String?,
      soloDiscardedValues: identical(soloDiscardedValues, _unset)
          ? this.soloDiscardedValues
          : soloDiscardedValues as List<CardValue>?,
      pendingChipDiscardPlayerId:
          identical(pendingChipDiscardPlayerId, _unset)
              ? this.pendingChipDiscardPlayerId
              : pendingChipDiscardPlayerId as String?,
      lastRoundSummary: identical(lastRoundSummary, _unset)
          ? this.lastRoundSummary
          : lastRoundSummary as List<RoundPlayerScore>?,
      winners: identical(winners, _unset)
          ? this.winners
          : winners as List<String>?,
    );
  }
}
