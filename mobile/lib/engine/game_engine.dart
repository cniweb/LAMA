import 'dart:math' as math;

import '../models/lama_models.dart';
import 'deck.dart';

/// Pluskarte? (z. B. `1+` bis `6+`)
bool isPlusCard(CardValue card) => card.isPlusCard;

/// Goldenes Lama (Crazy Edition): Joker + Reset + 30-Punkte-Strafkarte.
bool isGoldenLlama(CardValue card) => card.isGoldenLama;

/// Skip-Karte (Crazy Edition): nächster aktiver Spieler wird übersprungen.
bool isSkipCard(CardValue card) => card.isSkip;

/// Draw-Two-Karte (Crazy Edition): nächster aktiver Spieler zieht 2 und setzt aus.
bool isDrawTwoCard(CardValue card) => card.isDrawTwo;

/// Gift-Karte (Crazy Edition): höchste Handkarte automatisch weitergeben.
bool isGiftCard(CardValue card) => card.isGift;

/// Zahllose Crazy-Aktionskarte (Skip/Draw-Two/Gift)?
bool isActionCard(CardValue card) => card.isActionCard;

/// Zahlenwert einer Pluskarte (`1+` -> `1`), sonst `null`.
int? plusBaseValue(CardValue card) => card.isPlusCard ? card.baseNumber : null;

/// Prüft, ob `candidate` regelkonform auf `topCard` abgelegt werden darf.
bool canPlayCard(CardValue topCard, CardValue candidate) {
  // Pinkes Lama passt immer (Joker).
  if (candidate == CardValue.pinkLama) return true;

  // Crazy Edition: goldenes Lama und zahllose Aktionskarten (SK/D2/GF)
  // sind beim Ablegen immer legbar (Joker/zahllos).
  if (isGoldenLlama(candidate) || isActionCard(candidate)) return true;

  // Crazy Edition: liegt oben ein goldenes Lama (Reset) oder eine zahllose
  // Aktionskarte, darf eine beliebige Folgekarte gelegt werden.
  if (isGoldenLlama(topCard) || isActionCard(topCard)) return true;

  // Auf pinkes Lama nur Lama oder 1 (Plus-1 zählt als 1).
  if (topCard == CardValue.pinkLama) {
    return candidate == CardValue.lama || candidate.baseNumber == 1;
  }

  // Auf normales Lama nur Lama oder 1 (Plus-1 zählt als 1).
  if (topCard == CardValue.lama) {
    return candidate == CardValue.lama || candidate.baseNumber == 1;
  }

  final topNum = topCard.baseNumber;
  if (topNum == 6) {
    return candidate.baseNumber == 6 || candidate == CardValue.lama;
  }

  if (candidate == CardValue.lama) return false;

  final candNum = candidate.baseNumber;
  if (topNum == null || candNum == null) return false;
  return candNum == topNum || candNum == topNum + 1;
}

/// Basiswert für Solo-Einmaligkeit:
/// Plus -> Zahl (`1..6`), `L`/`PL`/`GL` -> `'L'` (Lama-Gruppe),
/// zahllose Aktionskarten (`SK`/`D2`/`GF`) -> je eigener Schlüssel.
Object soloKey(CardValue card) {
  if (card.isLlamaGroup) return 'L';
  final base = card.baseNumber;
  if (base != null) return base;
  return card.toJson();
}

/// Prüft, ob im Solo-Endspurt bereits eine Karte derselben Solo-Gruppe gelegt wurde.
bool soloAlreadyPlayed(List<CardValue>? values, CardValue card) {
  if (values == null || values.isEmpty) return false;
  final key = soloKey(card);
  return values.any((v) => soloKey(v) == key);
}

/// Sortierschlüssel für Client-Hand:
/// `1..6`, Plus direkt nach Basis (`+0.5`), dann `L`/`PL`/`GL`, zuletzt `SK`/`D2`/`GF`.
double cardSortKey(CardValue card) {
  switch (card) {
    case CardValue.lama:
      return 100;
    case CardValue.pinkLama:
      return 101;
    case CardValue.goldenLama:
      return 102;
    case CardValue.skip:
      return 110;
    case CardValue.drawTwo:
      return 111;
    case CardValue.gift:
      return 112;
    default:
      final base = card.baseNumber ?? 0;
      return card.isPlusCard ? base + 0.5 : base.toDouble();
  }
}

/// Berechnet die Runden-Minuspunkte nach dem Einmaligkeitsprinzip.
/// Lama-Gruppe zählt nur die höchste vorhandene Stufe einmal: `GL` (30) > `PL` (20) > `L` (10).
/// Aktionskarten (`SK`, `D2`, `GF`) zählen 0 Punkte.
int calculateUniquePoints(Iterable<CardValue> cards) {
  final seenNumbers = <int>{};
  var hasLlama = false;
  var hasPinkLlama = false;
  var hasGoldenLlama = false;

  for (final card in cards) {
    if (card == CardValue.goldenLama) {
      hasGoldenLlama = true;
    } else if (card == CardValue.pinkLama) {
      hasPinkLlama = true;
    } else if (card == CardValue.lama) {
      hasLlama = true;
    } else if (isActionCard(card)) {
      // Zahllose Aktionskarten (SK/D2/GF) zählen 0 Minuspunkte.
    } else {
      final base = card.baseNumber;
      if (base != null) {
        seenNumbers.add(base);
      }
    }
  }

  var total = 0;
  for (final n in seenNumbers) {
    total += n;
  }
  if (hasGoldenLlama) {
    total += 30;
  } else if (hasPinkLlama) {
    total += 20;
  } else if (hasLlama) {
    total += 10;
  }
  return total;
}

/// Rechnet Minuspunkte greedy in Chips um (Party & Crazy nutzen 20er-Pink-Chips).
ChipCount pointsToChips(
  int points, [
  GameVariant variant = GameVariant.classic,
]) {
  if (variant == GameVariant.party || variant == GameVariant.crazy) {
    final pink = points ~/ 20;
    final rest = points % 20;
    final black = rest ~/ 10;
    final white = rest % 10;
    return ChipCount(white: white, black: black, pink: pink);
  }
  final black = points ~/ 10;
  final white = points % 10;
  return ChipCount(white: white, black: black, pink: 0);
}

int totalChipScore(ChipCount chips) => chips.totalPoints;

ChipCount normalizeChips(ChipCount? chips) => chips ?? const ChipCount();

bool isSoloEndspurt(GameState state) {
  final activeCount = getActivePlayerCount(state);
  return activeCount == 1 && state.playerOrder.length > 1;
}

int getActivePlayerCount(GameState state) {
  return state.playerOrder
      .where((id) => state.players[id]?.status == PlayerStatus.active)
      .length;
}

int getNextActiveTurnIndex(
  List<String> playerOrder,
  Map<String, Player> players,
  int currentIndex,
) {
  final total = playerOrder.length;
  if (total == 0) return 0;
  for (var i = 1; i <= total; i++) {
    final nextIdx = (currentIndex + i) % total;
    final nextId = playerOrder[nextIdx];
    if (players[nextId]?.status == PlayerStatus.active) {
      return nextIdx;
    }
  }
  return currentIndex;
}

int _giftRank(CardValue card) {
  if (card == CardValue.goldenLama) return 30;
  if (card == CardValue.pinkLama) return 20;
  if (card == CardValue.lama) return 10;
  if (isActionCard(card)) return 0;
  return card.baseNumber ?? 0;
}

/// Höchste Handkarte für die Gift-Weitergabe (`GL` 30 > `PL` 20 > `L` 10 > `6..1` > Action 0).
CardValue? highestHandCard(List<CardValue> hand) {
  if (hand.isEmpty) return null;
  var best = hand.first;
  for (final card in hand) {
    if (_giftRank(card) > _giftRank(best)) {
      best = card;
    }
  }
  return best;
}

/// Aktiver Mitspieler mit den wenigsten Handkarten (exklusive `excludeId`).
/// Bei Gleichstand gewinnt der nächste in Zugreihenfolge ab `excludeId`.
String? fewestCardsActivePlayerId(GameState state, String excludeId) {
  final total = state.playerOrder.length;
  if (total == 0) return null;
  final startIdx = state.playerOrder.indexOf(excludeId);
  String? bestId;
  var bestCount = 1 << 30;

  for (var i = 1; i <= total; i++) {
    final idx = startIdx == -1 ? (i - 1) % total : (startIdx + i) % total;
    final id = state.playerOrder[idx];
    if (id == excludeId) continue;
    final player = state.players[id];
    if (player?.status != PlayerStatus.active) continue;
    if (player!.hand.length < bestCount) {
      bestCount = player.hand.length;
      bestId = id;
    }
  }
  return bestId;
}

GameState createInitialGameState(
  String roomCode,
  String hostId, [
  GameVariant variant = GameVariant.classic,
]) {
  return GameState(
    roomCode: roomCode,
    hostId: hostId,
    variant: variant,
    phase: GamePhase.lobby,
    roundNumber: 0,
    players: const <String, Player>{},
    playerOrder: const <String>[],
    turnIndex: 0,
    drawPile: const <CardValue>[],
    discardPile: const <CardValue>[],
  );
}

GameState migrateGameState(GameState state) {
  final updatedPlayers = <String, Player>{
    for (final entry in state.players.entries)
      entry.key: entry.value.copyWith(chips: normalizeChips(entry.value.chips)),
  };
  return state.copyWith(players: updatedPlayers);
}

GameState addPlayerToRoom(GameState state, String id, String name) {
  final existing = state.players[id];
  if (existing != null) {
    final trimmed = name.trim();
    final reconnected = existing.copyWith(
      chips: normalizeChips(existing.chips),
      name: trimmed.isNotEmpty ? trimmed : existing.name,
      connected: true,
      status: existing.status == PlayerStatus.disconnected
          ? PlayerStatus.active
          : existing.status,
    );
    return state.copyWith(
      players: <String, Player>{...state.players, id: reconnected},
    );
  }

  if (state.phase != GamePhase.lobby) {
    throw const LamaGameException('Das Spiel hat bereits begonnen.');
  }

  if (state.playerOrder.length >= 6) {
    throw const LamaGameException('Der Raum ist mit 6 Spielern voll.');
  }

  final trimmed = name.trim();
  final newPlayer = Player(
    id: id,
    name: trimmed.isNotEmpty
        ? trimmed
        : 'Spieler ${state.playerOrder.length + 1}',
    chips: const ChipCount(),
    totalScore: 0,
    hand: const <CardValue>[],
    foldedHand: const <CardValue>[],
    status: PlayerStatus.active,
    connected: true,
  );

  return state.copyWith(
    players: <String, Player>{...state.players, id: newPlayer},
    playerOrder: <String>[...state.playerOrder, id],
  );
}

/// Startet einen neuen Durchgang (teilt je 6 Karten aus, deckt 1 Ablagekarte auf).
GameState startRound(
  GameState state, {
  String? starterPlayerId,
  math.Random? random,
}) {
  if (state.playerOrder.length < 2) {
    throw const LamaGameException('Es werden mindestens 2 Spieler benötigt.');
  }

  final rng = random ?? math.Random();
  final deck = shuffleDeck(createDeck(state.variant), rng);
  final updatedPlayers = <String, Player>{};

  for (final pid in state.playerOrder) {
    final hand = List<CardValue>.of(deck.sublist(0, 6));
    deck.removeRange(0, 6);
    final existing = state.players[pid]!;
    updatedPlayers[pid] = existing.copyWith(
      chips: normalizeChips(existing.chips),
      hand: hand,
      foldedHand: const <CardValue>[],
      status: PlayerStatus.active,
    );
  }

  if (deck.isEmpty) {
    throw const LamaGameException(
      'Das Deck ist leer, es kann kein Ablagestapel gebildet werden.',
    );
  }
  final topDiscard = deck.removeLast();
  final discardPile = <CardValue>[topDiscard];
  final drawPile = List<CardValue>.of(deck);

  int turnIndex;
  if (starterPlayerId != null && state.playerOrder.contains(starterPlayerId)) {
    turnIndex = state.playerOrder.indexOf(starterPlayerId);
  } else if (state.lastRoundFinisherId != null &&
      state.playerOrder.contains(state.lastRoundFinisherId)) {
    turnIndex = state.playerOrder.indexOf(state.lastRoundFinisherId!);
  } else {
    turnIndex = rng.nextInt(state.playerOrder.length);
  }

  return state.copyWith(
    phase: GamePhase.inRound,
    roundNumber: state.roundNumber + 1,
    players: updatedPlayers,
    turnIndex: turnIndex,
    drawPile: drawPile,
    discardPile: discardPile,
    firstRoundExiterId: null,
    soloDiscardedValues: null,
    pendingChipDiscardPlayerId: null,
    lastRoundSummary: null,
    winners: null,
  );
}

/// Startet aus der `ROUND_SUMMARY`-Phase heraus den nächsten Durchgang.
GameState startNextRound(GameState state, {math.Random? random}) {
  if (state.phase != GamePhase.roundSummary) {
    throw const LamaGameException('Runde noch nicht abgeschlossen.');
  }
  return startRound(
    state,
    starterPlayerId: state.lastRoundFinisherId,
    random: random,
  );
}

GameState playCard(GameState state, String playerId, CardValue card) {
  if (state.phase != GamePhase.inRound) {
    throw const LamaGameException('Kein Durchgang aktiv.');
  }

  // §6.20: Während der Bonus-Chip-Abgabe ist die Runde für alle beendet.
  if (state.pendingChipDiscardPlayerId != null) {
    throw const LamaGameException(
      'Die Runde ist beendet. Es wird auf die Bonus-Chip-Abgabe gewartet.',
    );
  }

  final currentTurnPlayerId = state.playerOrder[state.turnIndex];
  if (currentTurnPlayerId != playerId) {
    throw const LamaGameException('Du bist nicht an der Reihe.');
  }

  final player = state.players[playerId];
  if (player == null || player.status != PlayerStatus.active) {
    throw const LamaGameException('Spieler ist nicht aktiv.');
  }

  final cardIndex = player.hand.indexOf(card);
  if (cardIndex == -1) {
    throw const LamaGameException(
      'Diese Karte befindet sich nicht auf deiner Hand.',
    );
  }

  final topCard =
      state.discardPile.isNotEmpty ? state.discardPile.last : null;
  if (topCard == null || !canPlayCard(topCard, card)) {
    throw LamaGameException(
      'Karte ${card.shortLabel} kann nicht auf ${topCard?.shortLabel} gelegt werden.',
    );
  }

  if (isSoloEndspurt(state) &&
      soloAlreadyPlayed(state.soloDiscardedValues, card)) {
    throw const LamaGameException(
      'Im Solo-Endspurt wurde dieser Kartenwert bereits abgelegt.',
    );
  }

  final newHand = List<CardValue>.of(player.hand)..removeAt(cardIndex);
  final updatedPlayer = player.copyWith(hand: newHand);
  final updatedDiscardPile = <CardValue>[...state.discardPile, card];
  final soloValues = (isSoloEndspurt(state) || getActivePlayerCount(state) == 1)
      ? <CardValue>[...(state.soloDiscardedValues ?? const <CardValue>[]), card]
      : state.soloDiscardedValues;

  // Letzte Handkarte abgelegt -> Runde endet sofort für alle.
  if (newHand.isEmpty) {
    return settleRound(
      state.copyWith(
        discardPile: updatedDiscardPile,
        soloDiscardedValues: soloValues,
        firstRoundExiterId: state.firstRoundExiterId ?? playerId,
        players: <String, Player>{...state.players, playerId: updatedPlayer},
      ),
      playerId,
    );
  }

  // Party/Crazy Edition: Pluskarte -> derselbe Spieler ist sofort nochmal am Zug.
  if (isPlusCard(card)) {
    return state.copyWith(
      discardPile: updatedDiscardPile,
      soloDiscardedValues: soloValues,
      players: <String, Player>{...state.players, playerId: updatedPlayer},
      turnIndex: state.turnIndex,
    );
  }

  // Crazy Edition: Gift -> höchste Handkarte an aktiven Mitspieler mit wenigsten Karten.
  if (isGiftCard(card)) {
    final playersAfterGift = <String, Player>{
      ...state.players,
      playerId: updatedPlayer,
    };
    final targetId = fewestCardsActivePlayerId(state, playerId);
    final giftCard = highestHandCard(updatedPlayer.hand);
    if (targetId != null && giftCard != null) {
      final giverHand = List<CardValue>.of(updatedPlayer.hand);
      final giftIdx = giverHand.indexOf(giftCard);
      if (giftIdx != -1) {
        giverHand.removeAt(giftIdx);
      }
      final target = state.players[targetId]!;
      playersAfterGift[playerId] = updatedPlayer.copyWith(hand: giverHand);
      playersAfterGift[targetId] = target.copyWith(
        hand: <CardValue>[...target.hand, giftCard],
      );
    }
    final nextTurnIndex = getNextActiveTurnIndex(
      state.playerOrder,
      playersAfterGift,
      state.turnIndex,
    );
    return state.copyWith(
      discardPile: updatedDiscardPile,
      soloDiscardedValues: soloValues,
      players: playersAfterGift,
      turnIndex: nextTurnIndex,
    );
  }

  final playersAfterPlay = <String, Player>{
    ...state.players,
    playerId: updatedPlayer,
  };

  // Crazy Edition: Skip -> nächster aktiver Spieler wird übersprungen.
  if (isSkipCard(card)) {
    final afterFirst = getNextActiveTurnIndex(
      state.playerOrder,
      playersAfterPlay,
      state.turnIndex,
    );
    final afterSkip = getNextActiveTurnIndex(
      state.playerOrder,
      playersAfterPlay,
      afterFirst,
    );
    return state.copyWith(
      discardPile: updatedDiscardPile,
      soloDiscardedValues: soloValues,
      players: playersAfterPlay,
      turnIndex: afterSkip,
    );
  }

  // Crazy Edition: Draw-Two -> nächster aktiver Spieler zieht bis zu 2 Karten und setzt aus.
  if (isDrawTwoCard(card)) {
    if (isSoloEndspurt(state)) {
      final soloNext = getNextActiveTurnIndex(
        state.playerOrder,
        playersAfterPlay,
        state.turnIndex,
      );
      return state.copyWith(
        discardPile: updatedDiscardPile,
        soloDiscardedValues: soloValues,
        players: playersAfterPlay,
        turnIndex: soloNext,
      );
    }
    final victimIndex = getNextActiveTurnIndex(
      state.playerOrder,
      playersAfterPlay,
      state.turnIndex,
    );
    final victimId = state.playerOrder[victimIndex];
    final victim = playersAfterPlay[victimId];
    final newDrawPile = List<CardValue>.of(state.drawPile);
    final drawn = <CardValue>[];
    for (var i = 0; i < 2; i++) {
      if (newDrawPile.isEmpty) break;
      drawn.add(newDrawPile.removeLast());
    }
    if (victim != null) {
      playersAfterPlay[victimId] = victim.copyWith(
        hand: <CardValue>[...victim.hand, ...drawn],
      );
    }
    final afterVictim = getNextActiveTurnIndex(
      state.playerOrder,
      playersAfterPlay,
      victimIndex,
    );
    return state.copyWith(
      discardPile: updatedDiscardPile,
      drawPile: newDrawPile,
      soloDiscardedValues: soloValues,
      players: playersAfterPlay,
      turnIndex: afterVictim,
    );
  }

  final nextTurnIndex = getNextActiveTurnIndex(
    state.playerOrder,
    playersAfterPlay,
    state.turnIndex,
  );

  return state.copyWith(
    discardPile: updatedDiscardPile,
    soloDiscardedValues: soloValues,
    players: playersAfterPlay,
    turnIndex: nextTurnIndex,
  );
}

GameState drawCard(GameState state, String playerId) {
  if (state.phase != GamePhase.inRound) {
    throw const LamaGameException('Kein Durchgang aktiv.');
  }

  if (state.pendingChipDiscardPlayerId != null) {
    throw const LamaGameException(
      'Die Runde ist beendet. Es wird auf die Bonus-Chip-Abgabe gewartet.',
    );
  }

  final currentTurnPlayerId = state.playerOrder[state.turnIndex];
  if (currentTurnPlayerId != playerId) {
    throw const LamaGameException('Du bist nicht an der Reihe.');
  }

  final player = state.players[playerId];
  if (player == null || player.status != PlayerStatus.active) {
    throw const LamaGameException('Spieler ist nicht aktiv.');
  }

  if (isSoloEndspurt(state)) {
    throw const LamaGameException(
      'Im Solo-Endspurt darf keine Karte mehr gezogen werden.',
    );
  }

  if (state.drawPile.isEmpty) {
    throw const LamaGameException(
      'Der Nachziehstapel ist leer. Du musst ablegen oder aussteigen.',
    );
  }

  final newDrawPile = List<CardValue>.of(state.drawPile);
  final drawnCard = newDrawPile.removeLast();

  final updatedPlayer = player.copyWith(
    hand: <CardValue>[...player.hand, drawnCard],
  );
  final updatedPlayers = <String, Player>{
    ...state.players,
    playerId: updatedPlayer,
  };

  final nextTurnIndex = getNextActiveTurnIndex(
    state.playerOrder,
    updatedPlayers,
    state.turnIndex,
  );

  return state.copyWith(
    drawPile: newDrawPile,
    players: updatedPlayers,
    turnIndex: nextTurnIndex,
  );
}

GameState foldPlayer(GameState state, String playerId) {
  if (state.phase != GamePhase.inRound) {
    throw const LamaGameException('Kein Durchgang aktiv.');
  }

  if (state.pendingChipDiscardPlayerId != null) {
    throw const LamaGameException(
      'Die Runde ist beendet. Es wird auf die Bonus-Chip-Abgabe gewartet.',
    );
  }

  final currentTurnPlayerId = state.playerOrder[state.turnIndex];
  if (currentTurnPlayerId != playerId) {
    throw const LamaGameException('Du bist nicht an der Reihe.');
  }

  final player = state.players[playerId];
  if (player == null || player.status != PlayerStatus.active) {
    throw const LamaGameException('Spieler ist nicht aktiv.');
  }

  final updatedPlayer = player.copyWith(
    foldedHand: List<CardValue>.of(player.hand),
    hand: const <CardValue>[],
    status: PlayerStatus.folded,
  );

  final updatedPlayers = <String, Player>{
    ...state.players,
    playerId: updatedPlayer,
  };

  final remainingActive = state.playerOrder
      .where((id) => updatedPlayers[id]?.status == PlayerStatus.active)
      .length;

  final firstExiter = state.firstRoundExiterId ?? playerId;
  final soloStarted = remainingActive == 1;

  if (remainingActive == 0) {
    return settleRound(
      state.copyWith(
        players: updatedPlayers,
        firstRoundExiterId: firstExiter,
      ),
      null,
      playerId,
    );
  }

  final nextTurnIndex = getNextActiveTurnIndex(
    state.playerOrder,
    updatedPlayers,
    state.turnIndex,
  );

  return state.copyWith(
    players: updatedPlayers,
    firstRoundExiterId: firstExiter,
    soloDiscardedValues: soloStarted
        ? (state.soloDiscardedValues ?? const <CardValue>[])
        : state.soloDiscardedValues,
    turnIndex: nextTurnIndex,
  );
}

GameState settleRound(
  GameState state,
  String? finisherPlayerId, [
  String? lastFolderId,
]) {
  final roundSummary = <RoundPlayerScore>[];
  final updatedPlayers = <String, Player>{};
  final variant = state.variant;

  // §6.15 Rundenstarter: Wer alle Karten loswurde, beginnt; sonst Erst-Aussteiger.
  final endingPlayerId = finisherPlayerId ??
      state.firstRoundExiterId ??
      lastFolderId ??
      (state.playerOrder.isNotEmpty
          ? state.playerOrder[state.turnIndex]
          : null);

  for (final pid in state.playerOrder) {
    final p = state.players[pid]!;
    final remainingCards = List<CardValue>.of(
      p.hand.isNotEmpty ? p.hand : p.foldedHand,
    );
    final points = calculateUniquePoints(remainingCards);
    final addedChips = pointsToChips(points, variant);
    final baseChips = normalizeChips(p.chips);

    final newChips = ChipCount(
      white: baseChips.white + addedChips.white,
      black: baseChips.black + addedChips.black,
      pink: baseChips.pink + addedChips.pink,
    );
    final newTotal = newChips.totalPoints;

    updatedPlayers[pid] = p.copyWith(
      chips: newChips,
      totalScore: newTotal,
      hand: const <CardValue>[],
      foldedHand: remainingCards,
      status: PlayerStatus.active,
    );

    roundSummary.add(
      RoundPlayerScore(
        playerId: pid,
        playerName: p.name,
        cards: remainingCards,
        uniquePoints: points,
        chipsAdded: addedChips,
        totalScoreAfterRound: newTotal,
      ),
    );
  }

  String? pendingChipDiscardPlayerId;
  if (finisherPlayerId != null) {
    final finisher = updatedPlayers[finisherPlayerId];
    if (finisher != null && finisher.chips.hasAny) {
      pendingChipDiscardPlayerId = finisherPlayerId;
    }
  }

  final someoneReached40 =
      updatedPlayers.values.any((p) => p.totalScore >= 40);

  return state.copyWith(
    phase: pendingChipDiscardPlayerId != null
        ? GamePhase.inRound
        : someoneReached40
            ? GamePhase.gameOver
            : GamePhase.roundSummary,
    players: updatedPlayers,
    lastRoundFinisherId: endingPlayerId,
    soloDiscardedValues: null,
    pendingChipDiscardPlayerId: pendingChipDiscardPlayerId,
    lastRoundSummary: roundSummary,
    winners: (someoneReached40 && pendingChipDiscardPlayerId == null)
        ? determineWinners(updatedPlayers)
        : null,
  );
}

GameState exchangeWhiteForBlack(GameState state, String playerId) {
  return exchangeChipsUp(state, playerId, ChipType.white);
}

/// Tausch aufwärts: `10` weiß -> `1` schwarz, `2` schwarz -> `1` pink (Party & Crazy).
GameState exchangeChipsUp(
  GameState state,
  String playerId, [
  ChipType from = ChipType.white,
]) {
  final player = state.players[playerId];
  if (player == null) {
    throw const LamaGameException('Spieler nicht gefunden.');
  }
  final chips = normalizeChips(player.chips);

  if (from == ChipType.white) {
    if (chips.white < 10) {
      throw const LamaGameException(
        'Mindestens 10 weiße Chips für den Tausch erforderlich.',
      );
    }
    final updated = ChipCount(
      white: chips.white - 10,
      black: chips.black + 1,
      pink: chips.pink,
    );
    final updatedPlayer = player.copyWith(
      chips: updated,
      totalScore: updated.totalPoints,
    );
    return state.copyWith(
      players: <String, Player>{...state.players, playerId: updatedPlayer},
    );
  }

  if (from == ChipType.black) {
    if (state.variant != GameVariant.party &&
        state.variant != GameVariant.crazy) {
      throw const LamaGameException(
        'Pinke Chips gibt es nur in der Party- und Crazy-Edition.',
      );
    }
    if (chips.black < 2) {
      throw const LamaGameException(
        'Mindestens 2 schwarze Chips für den Tausch in pink erforderlich.',
      );
    }
    final updated = ChipCount(
      white: chips.white,
      black: chips.black - 2,
      pink: chips.pink + 1,
    );
    final updatedPlayer = player.copyWith(
      chips: updated,
      totalScore: updated.totalPoints,
    );
    return state.copyWith(
      players: <String, Player>{...state.players, playerId: updatedPlayer},
    );
  }

  throw const LamaGameException(
    'Pinke Chips können nicht weiter aufwärts getauscht werden.',
  );
}

GameState resetGameForNewMatch(GameState state) {
  final updatedPlayers = <String, Player>{};
  for (final pid in state.playerOrder) {
    final p = state.players[pid];
    if (p == null) continue;
    updatedPlayers[pid] = p.copyWith(
      chips: const ChipCount(),
      totalScore: 0,
      hand: const <CardValue>[],
      foldedHand: const <CardValue>[],
      status: PlayerStatus.active,
    );
  }
  return state.copyWith(
    phase: GamePhase.lobby,
    roundNumber: 0,
    players: updatedPlayers,
    turnIndex: 0,
    drawPile: const <CardValue>[],
    discardPile: const <CardValue>[],
    lastRoundFinisherId: null,
    firstRoundExiterId: null,
    soloDiscardedValues: null,
    pendingChipDiscardPlayerId: null,
    lastRoundSummary: null,
    winners: null,
  );
}

GameState removePlayerFromLobby(GameState state, String playerId) {
  if (state.phase != GamePhase.lobby) {
    throw const LamaGameException(
      'Spieler kann nur in der Lobby entfernt werden.',
    );
  }
  if (!state.players.containsKey(playerId)) {
    return state;
  }
  final rest = Map<String, Player>.of(state.players)..remove(playerId);
  final order = state.playerOrder.where((id) => id != playerId).toList();
  final hostId =
      state.hostId == playerId ? (order.isNotEmpty ? order.first : '') : state.hostId;

  return state.copyWith(
    players: rest,
    playerOrder: order,
    hostId: hostId,
    turnIndex: 0,
  );
}

GameState removePlayerFromGame(GameState state, String playerId) {
  if (!state.players.containsKey(playerId)) {
    return state;
  }
  if (state.phase == GamePhase.lobby) {
    return removePlayerFromLobby(state, playerId);
  }

  final rest = Map<String, Player>.of(state.players)..remove(playerId);
  final removedIndex = state.playerOrder.indexOf(playerId);
  final order = state.playerOrder.where((id) => id != playerId).toList();
  final hostId =
      state.hostId == playerId ? (order.isNotEmpty ? order.first : '') : state.hostId;

  var turnIndex = state.turnIndex;
  if (removedIndex != -1 && removedIndex < turnIndex) {
    turnIndex -= 1;
  }
  turnIndex = order.isNotEmpty ? turnIndex % order.length : 0;

  final firstRoundExiterId =
      state.firstRoundExiterId == playerId ? null : state.firstRoundExiterId;
  final lastRoundFinisherId =
      state.lastRoundFinisherId == playerId ? null : state.lastRoundFinisherId;
  final winners =
      state.winners?.where((wid) => wid != playerId).toList();
  final lastRoundSummary =
      state.lastRoundSummary?.where((s) => s.playerId != playerId).toList();

  final withoutPlayer = state.copyWith(
    players: rest,
    playerOrder: order,
    hostId: hostId,
    turnIndex: turnIndex,
    firstRoundExiterId: firstRoundExiterId,
    lastRoundFinisherId: lastRoundFinisherId,
    winners: winners,
    lastRoundSummary: lastRoundSummary,
    pendingChipDiscardPlayerId: state.pendingChipDiscardPlayerId == playerId
        ? null
        : state.pendingChipDiscardPlayerId,
  );

  if (state.pendingChipDiscardPlayerId == playerId) {
    final someoneReached40 = rest.values.any((p) => p.totalScore >= 40);
    return withoutPlayer.copyWith(
      phase: someoneReached40 ? GamePhase.gameOver : GamePhase.roundSummary,
      winners: someoneReached40 ? determineWinners(rest) : null,
    );
  }

  if (order.length < 2) {
    final lobbyPlayers = <String, Player>{};
    for (final pid in order) {
      final p = rest[pid];
      if (p == null) continue;
      lobbyPlayers[pid] = p.copyWith(
        hand: const <CardValue>[],
        foldedHand: const <CardValue>[],
        status: PlayerStatus.active,
      );
    }
    return withoutPlayer.copyWith(
      phase: GamePhase.lobby,
      players: lobbyPlayers,
      turnIndex: 0,
      drawPile: const <CardValue>[],
      discardPile: const <CardValue>[],
      firstRoundExiterId: null,
      soloDiscardedValues: null,
      pendingChipDiscardPlayerId: null,
      lastRoundSummary: null,
      winners: null,
    );
  }

  if (withoutPlayer.phase == GamePhase.inRound &&
      order.every((id) => rest[id]?.status != PlayerStatus.active)) {
    return settleRound(withoutPlayer, null, playerId);
  }

  return withoutPlayer;
}

GameState discardBonusChip(
  GameState state,
  String playerId,
  ChipType chipType,
) {
  if (state.pendingChipDiscardPlayerId != playerId) {
    throw const LamaGameException(
      'Du bist nicht berechtigt, einen Bonus-Chip abzugeben.',
    );
  }

  final player = state.players[playerId];
  if (player == null) {
    throw const LamaGameException('Spieler nicht gefunden.');
  }
  final chips = normalizeChips(player.chips);

  if (chipType == ChipType.white && chips.white <= 0) {
    throw const LamaGameException('Du hast keinen weißen Chip zum Abgeben.');
  }
  if (chipType == ChipType.black && chips.black <= 0) {
    throw const LamaGameException('Du hast keinen schwarzen Chip zum Abgeben.');
  }
  if (chipType == ChipType.pink && chips.pink <= 0) {
    throw const LamaGameException('Du hast keinen pinken Chip zum Abgeben.');
  }

  final updated = ChipCount(
    white: chipType == ChipType.white ? chips.white - 1 : chips.white,
    black: chipType == ChipType.black ? chips.black - 1 : chips.black,
    pink: chipType == ChipType.pink ? chips.pink - 1 : chips.pink,
  );
  final newTotal = updated.totalPoints;

  final updatedPlayer = player.copyWith(
    chips: updated,
    totalScore: newTotal,
  );
  final updatedPlayers = <String, Player>{
    ...state.players,
    playerId: updatedPlayer,
  };

  final updatedSummary = state.lastRoundSummary?.map((s) {
    if (s.playerId == playerId) {
      return s.copyWith(
        bonusChipReturned: chipType,
        totalScoreAfterRound: newTotal,
      );
    }
    return s;
  }).toList();

  final someoneReached40 =
      updatedPlayers.values.any((p) => p.totalScore >= 40);

  return state.copyWith(
    phase: someoneReached40 ? GamePhase.gameOver : GamePhase.roundSummary,
    players: updatedPlayers,
    pendingChipDiscardPlayerId: null,
    lastRoundSummary: updatedSummary,
    winners: someoneReached40 ? determineWinners(updatedPlayers) : null,
  );
}

List<String> determineWinners(Map<String, Player> players) {
  final playerList = players.values.toList();
  if (playerList.isEmpty) return const <String>[];

  var minScore = playerList.first.totalScore;
  for (final p in playerList) {
    if (p.totalScore < minScore) {
      minScore = p.totalScore;
    }
  }
  return playerList
      .where((p) => p.totalScore == minScore)
      .map((p) => p.id)
      .toList();
}

/// Erzeugt die Anti-Cheat-gefilterte Client-Sicht für `viewerSessionId`.
ClientRoomView filterStateForClient(
  GameState state,
  String viewerSessionId,
) {
  final migrated = migrateGameState(state);
  final viewer = migrated.players[viewerSessionId] ??
      Player(
        id: viewerSessionId,
        name: 'Zuschauer',
        chips: const ChipCount(),
        totalScore: 0,
        hand: const <CardValue>[],
        foldedHand: const <CardValue>[],
        status: PlayerStatus.active,
        connected: true,
      );

  final currentTurnPlayerId = migrated.playerOrder.isNotEmpty &&
          migrated.turnIndex >= 0 &&
          migrated.turnIndex < migrated.playerOrder.length
      ? migrated.playerOrder[migrated.turnIndex]
      : null;

  final awaitingBonusChip = migrated.pendingChipDiscardPlayerId != null;
  final isMyTurn = migrated.phase == GamePhase.inRound &&
      !awaitingBonusChip &&
      currentTurnPlayerId == viewerSessionId;

  final topDiscardCard =
      migrated.discardPile.isNotEmpty ? migrated.discardPile.last : null;

  final validPlays = <CardValue>[];
  final solo = isSoloEndspurt(migrated);
  if (isMyTurn && topDiscardCard != null && viewer.status == PlayerStatus.active) {
    final seen = <CardValue>{};
    for (final card in viewer.hand) {
      if (!seen.add(card)) continue;
      if (!canPlayCard(topDiscardCard, card)) continue;
      if (solo && soloAlreadyPlayed(migrated.soloDiscardedValues, card)) {
        continue;
      }
      validPlays.add(card);
    }
  }

  final canDraw = isMyTurn &&
      viewer.status == PlayerStatus.active &&
      migrated.drawPile.isNotEmpty &&
      !solo;
  final canFold = isMyTurn && viewer.status == PlayerStatus.active;

  final opponents = migrated.playerOrder
      .where((id) => id != viewerSessionId)
      .map((id) {
        final opp = migrated.players[id]!;
        final cardCount =
            opp.hand.isNotEmpty ? opp.hand.length : opp.foldedHand.length;
        return ClientOpponentView(
          id: opp.id,
          name: opp.name,
          chips: normalizeChips(opp.chips),
          totalScore: opp.totalScore,
          cardCount: cardCount,
          status: opp.status,
          connected: opp.connected,
          isTurn: migrated.phase == GamePhase.inRound &&
              !awaitingBonusChip &&
              currentTurnPlayerId == opp.id,
        );
      })
      .toList(growable: false);

  final winnersFormatted = migrated.winners
      ?.map(
        (wid) => WinnerInfo(
          id: wid,
          name: migrated.players[wid]?.name ?? 'Unbekannt',
          score: migrated.players[wid]?.totalScore ?? 0,
        ),
      )
      .toList(growable: false);

  final sortedHand = List<CardValue>.of(viewer.hand)
    ..sort((a, b) => cardSortKey(a).compareTo(cardSortKey(b)));

  return ClientRoomView(
    roomCode: migrated.roomCode,
    hostId: migrated.hostId,
    variant: migrated.variant,
    isHost: migrated.hostId == viewerSessionId,
    phase: migrated.phase,
    roundNumber: migrated.roundNumber,
    myPlayer: MyPlayerView(
      id: viewer.id,
      name: viewer.name,
      chips: normalizeChips(viewer.chips),
      totalScore: viewer.totalScore,
      hand: List<CardValue>.unmodifiable(sortedHand),
      status: viewer.status,
      isTurn: isMyTurn,
      validPlays: List<CardValue>.unmodifiable(validPlays),
      canDraw: canDraw,
      canFold: canFold,
    ),
    opponents: List<ClientOpponentView>.unmodifiable(opponents),
    topDiscardCard: topDiscardCard,
    discardPileCount: migrated.discardPile.length,
    drawPileCount: migrated.drawPile.length,
    isSoloEndspurt: solo,
    soloDiscardedValues: migrated.soloDiscardedValues != null
        ? List<CardValue>.unmodifiable(migrated.soloDiscardedValues!)
        : null,
    pendingChipDiscardPlayerId: migrated.pendingChipDiscardPlayerId,
    lastRoundSummary: migrated.lastRoundSummary != null
        ? List<RoundPlayerScore>.unmodifiable(migrated.lastRoundSummary!)
        : null,
    winners: winnersFormatted != null
        ? List<WinnerInfo>.unmodifiable(winnersFormatted)
        : null,
  );
}
