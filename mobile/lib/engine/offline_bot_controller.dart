import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import '../models/lama_models.dart';
import 'game_engine.dart' as engine;

/// Lokaler Offline-Spielcontroller mit 1 bis 5 intelligenten KI-Bots.
/// Benötigt keinerlei Netzwerkverbindung und nutzt dieselbe autoritative Engine
/// wie der Cloudflare-Worker-Server.
class OfflineBotGameController extends GameSessionController {
  static const String humanPlayerId = 'human';

  static const List<String> defaultBotNames = <String>[
    'Alpaka Anna',
    'Lama Leo',
    'Vicuña Vicky',
    'Guanako Gerd',
    'Puma Pia',
  ];

  final Duration botThinkDelay;
  final math.Random _random;

  late GameState _gameState;
  ClientRoomView? _roomState;
  String? _errorMessage;
  GameNotification? _latestNotification;
  Timer? _botTimer;
  bool _isDisposed = false;
  bool _hasLeft = false;

  OfflineBotGameController({
    required String playerName,
    required GameVariant variant,
    int botCount = 2,
    this.botThinkDelay = const Duration(milliseconds: 650),
    math.Random? random,
  }) : _random = random ?? math.Random() {
    final cleanName = playerName.trim().isEmpty ? 'Du' : playerName.trim();
    final clampedBots = botCount.clamp(1, 5);

    var state = engine.createInitialGameState(
      'OFFLINE',
      humanPlayerId,
      variant,
    );
    state = engine.addPlayerToRoom(state, humanPlayerId, cleanName);
    for (var i = 0; i < clampedBots; i++) {
      state = engine.addPlayerToRoom(
        state,
        'bot_${i + 1}',
        defaultBotNames[i],
      );
    }

    _gameState = state;
    _roomState = engine.filterStateForClient(_gameState, humanPlayerId);
  }

  /// Interner Spielzustand für deterministische Unit-Tests.
  @visibleForTesting
  GameState get debugGameState => _gameState;

  @override
  ClientRoomView? get roomState => _roomState;

  @override
  bool get isConnected => !_isDisposed && !_hasLeft;

  @override
  bool get isConnecting => false;

  @override
  bool get isOfflineMode => true;

  @override
  String? get errorMessage => _errorMessage;

  @override
  GameNotification? get latestNotification => _latestNotification;

  @override
  String? get shareableInviteText => null;

  @override
  Future<void> startGame() async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      if (_gameState.phase != GamePhase.lobby) {
        throw const LamaGameException('Das Spiel läuft bereits.');
      }
      // Im 1. Durchgang startet der menschliche Host direkt am Tisch;
      // ab Durchgang 2 gilt strikt die offizielle Starter-Regel (§6.15).
      final starter = _gameState.lastRoundFinisherId ?? humanPlayerId;
      _gameState = engine.startRound(
        _gameState,
        starterPlayerId: starter,
        random: _random,
      );
      _emitNotification('Das Spiel wurde gestartet!', NotificationTone.info);
    });
  }

  @override
  Future<void> playCard(CardValue card) async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      _gameState = engine.playCard(_gameState, humanPlayerId, card);
    });
  }

  @override
  Future<void> drawCard() async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      _gameState = engine.drawCard(_gameState, humanPlayerId);
    });
  }

  @override
  Future<void> fold() async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      final myName = _gameState.players[humanPlayerId]?.name ?? 'Du';
      _gameState = engine.foldPlayer(_gameState, humanPlayerId);
      _emitNotification(
        '$myName ist aus dem Durchgang ausgestiegen.',
        NotificationTone.info,
      );
    });
  }

  @override
  Future<void> discardChip(ChipType chipType) async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      final myName = _gameState.players[humanPlayerId]?.name ?? 'Du';
      _gameState = engine.discardBonusChip(
        _gameState,
        humanPlayerId,
        chipType,
      );
      _emitNotification(
        '$myName hat einen ${_chipLabel(chipType)}-Chip abgegeben! 🎉',
        NotificationTone.success,
      );
    });
  }

  @override
  Future<void> exchangeChips({required ChipType from}) async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      _gameState = engine.exchangeChipsUp(_gameState, humanPlayerId, from);
    });
  }

  @override
  Future<void> nextRound() async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      _gameState = engine.startNextRound(_gameState, random: _random);
      _emitNotification(
        'Durchgang ${_gameState.roundNumber} gestartet!',
        NotificationTone.info,
      );
    });
  }

  @override
  Future<void> newGame() async {
    if (_isDisposed || _hasLeft) return;
    _runGuarded(() {
      if (_gameState.phase != GamePhase.roundSummary &&
          _gameState.phase != GamePhase.gameOver) {
        throw const LamaGameException(
          'Neues Spiel erst nach Rundenende möglich.',
        );
      }
      _cancelBotTimer();
      _gameState = engine.resetGameForNewMatch(_gameState);
      _emitNotification(
        'Neues Spiel! Alle Punkte zurückgesetzt.',
        NotificationTone.info,
      );
    });
  }

  @override
  Future<void> leaveRoom() async {
    _cancelBotTimer();
    _hasLeft = true;
    _roomState = null;
    if (!_isDisposed) {
      notifyListeners();
    }
  }

  @override
  void clearError() {
    if (_isDisposed) return;
    if (_errorMessage != null) {
      _errorMessage = null;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    _cancelBotTimer();
    _isDisposed = true;
    super.dispose();
  }

  void _cancelBotTimer() {
    _botTimer?.cancel();
    _botTimer = null;
  }

  void _emitNotification(String text, NotificationTone tone) {
    _latestNotification = GameNotification(text: text, tone: tone);
  }

  void _runGuarded(void Function() action) {
    try {
      _errorMessage = null;
      action();
      _syncViewAndScheduleBots();
    } on LamaGameException catch (e) {
      _errorMessage = e.message;
      if (!_isDisposed) {
        notifyListeners();
      }
    } catch (e) {
      _errorMessage = e.toString();
      if (!_isDisposed) {
        notifyListeners();
      }
    }
  }

  void _syncViewAndScheduleBots() {
    if (_isDisposed || _hasLeft) return;
    _roomState = engine.filterStateForClient(_gameState, humanPlayerId);
    notifyListeners();
    _scheduleBotActionIfNeeded();
  }

  void _scheduleBotActionIfNeeded() {
    _cancelBotTimer();
    if (_isDisposed || _hasLeft) return;

    final pendingDiscardId = _gameState.pendingChipDiscardPlayerId;
    if (pendingDiscardId != null) {
      if (pendingDiscardId != humanPlayerId) {
        _botTimer = Timer(botThinkDelay, _executeBotChipDiscard);
      }
      return;
    }

    if (_gameState.phase != GamePhase.inRound) return;
    if (_gameState.playerOrder.isEmpty) return;

    final currentTurnId = _gameState.playerOrder[_gameState.turnIndex];
    if (currentTurnId != humanPlayerId) {
      _botTimer = Timer(botThinkDelay, _executeBotTurn);
    }
  }

  void _executeBotChipDiscard() {
    if (_isDisposed || _hasLeft) return;
    final botId = _gameState.pendingChipDiscardPlayerId;
    if (botId == null || botId == humanPlayerId) return;

    final bot = _gameState.players[botId];
    if (bot == null) return;

    // Vor der Rückgabe Chips optimal aufwärts tauschen, damit der Bot den
    // bestmöglichen Chip (20er Pink > 10er Schwarz > 1er Weiß) abgeben kann!
    _autoUpgradeBotChips(botId);

    final refreshedBot = _gameState.players[botId]!;
    final chips = refreshedBot.chips;
    final ChipType chosenChip;
    if (chips.pink > 0) {
      chosenChip = ChipType.pink;
    } else if (chips.black > 0) {
      chosenChip = ChipType.black;
    } else {
      chosenChip = ChipType.white;
    }

    _gameState = engine.discardBonusChip(_gameState, botId, chosenChip);
    _emitNotification(
      '${refreshedBot.name} hat einen ${_chipLabel(chosenChip)}-Chip abgegeben! 🎉',
      NotificationTone.success,
    );
    _syncViewAndScheduleBots();
  }

  void _autoUpgradeBotChips(String botId) {
    var bot = _gameState.players[botId];
    while (bot != null && bot.chips.white >= 10) {
      _gameState = engine.exchangeChipsUp(_gameState, botId, ChipType.white);
      bot = _gameState.players[botId];
    }
    if (_gameState.variant.hasPinkChips) {
      while (bot != null && bot.chips.black >= 2) {
        _gameState = engine.exchangeChipsUp(_gameState, botId, ChipType.black);
        bot = _gameState.players[botId];
      }
    }
  }

  void _executeBotTurn() {
    if (_isDisposed || _hasLeft) return;
    if (_gameState.phase != GamePhase.inRound ||
        _gameState.pendingChipDiscardPlayerId != null) {
      return;
    }

    final botId = _gameState.playerOrder[_gameState.turnIndex];
    if (botId == humanPlayerId) return;

    final bot = _gameState.players[botId];
    if (bot == null || bot.status != PlayerStatus.active) return;

    _autoUpgradeBotChips(botId);

    final botView = engine.filterStateForClient(_gameState, botId).myPlayer;
    final validPlays = botView.validPlays;

    if (validPlays.isNotEmpty) {
      final chosenCard = _chooseBestCardToPlay(bot, validPlays);
      _gameState = engine.playCard(_gameState, botId, chosenCard);
      _syncViewAndScheduleBots();
      return;
    }

    if (botView.canDraw && _shouldBotDraw(botId, bot)) {
      _gameState = engine.drawCard(_gameState, botId);
      _syncViewAndScheduleBots();
      return;
    }

    // Keine Karte legbar und Ziehen nicht möglich oder zu riskant -> Aussteigen.
    _gameState = engine.foldPlayer(_gameState, botId);
    _emitNotification(
      '${bot.name} ist aus dem Durchgang ausgestiegen.',
      NotificationTone.info,
    );
    _syncViewAndScheduleBots();
  }

  CardValue _chooseBestCardToPlay(
    Player bot,
    List<CardValue> validPlays,
  ) {
    if (validPlays.length == 1 || bot.hand.length == 1) {
      return validPlays.first;
    }

    final solo = engine.isSoloEndspurt(_gameState);
    final activeCount = engine.getActivePlayerCount(_gameState);
    final currentPenalty = engine.calculateUniquePoints(bot.hand);

    final nextIdx = engine.getNextActiveTurnIndex(
      _gameState.playerOrder,
      _gameState.players,
      _gameState.turnIndex,
    );
    final nextPlayer = _gameState.players[_gameState.playerOrder[nextIdx]];
    final nextPlayerCards = nextPlayer?.hand.length ?? 99;

    var bestCard = validPlays.first;
    var bestScore = double.negativeInfinity;

    for (final candidate in validPlays) {
      final remaining = List<CardValue>.of(bot.hand)..remove(candidate);

      // Bei Gift wird zusätzlich die höchste verbleibende Karte verschenkt.
      CardValue? gifted;
      if (candidate.isGift && !solo && remaining.isNotEmpty) {
        gifted = engine.highestHandCard(remaining);
        if (gifted != null) {
          remaining.remove(gifted);
        }
      }

      final penaltyAfter = engine.calculateUniquePoints(remaining);
      final pointsSaved = currentPenalty - penaltyAfter;

      var score = pointsSaved * 10.0 + candidate.penaltyPoints * 1.5;

      // Pluskarten geben sofort einen Extra-Zug!
      if (candidate.isPlusCard) {
        final soloAfter = solo
            ? <CardValue>[
                ...(_gameState.soloDiscardedValues ?? const <CardValue>[]),
                candidate,
              ]
            : null;
        final hasFollowUp = remaining.any(
          (next) =>
              engine.canPlayCard(candidate, next) &&
              (!solo || !engine.soloAlreadyPlayed(soloAfter, next)),
        );
        score += hasFollowUp ? 180.0 : 45.0;
      }

      // Gift: hoher taktischer Bonus, wenn eine teure Strafkarte verschenkt wird.
      if (candidate.isGift) {
        if (!solo && gifted != null) {
          score += gifted.penaltyPoints * 5.0 + 25.0;
        } else {
          score -= 15.0;
        }
      }

      // Draw-Two: stark gegen nächsten Spieler mit wenigen Handkarten.
      if (candidate.isDrawTwo) {
        if (solo) {
          score -= 10.0;
        } else if (nextPlayerCards <= 2) {
          score += 160.0;
        } else {
          score += 35.0;
        }
      }

      // Skip: bei nur 2 aktiven Spielern ist der Bot sofort wieder am Zug!
      if (candidate.isSkip) {
        if (activeCount == 2) {
          score += 85.0;
        } else if (nextPlayerCards <= 2) {
          score += 70.0;
        } else {
          score += 20.0;
        }
      }

      // Pinkes Lama als Joker leicht schonen, falls eine gleichwertige Nicht-Joker-Karte
      // denselben Punkteabbau bringt; Goldenes Lama (30 Pkt.!) hingegen immer schnell abwerfen.
      if (candidate.isPinkLama && pointsSaved == 0) {
        score -= 12.0;
      }

      if (score > bestScore) {
        bestScore = score;
        bestCard = candidate;
      }
    }

    return bestCard;
  }

  bool _shouldBotDraw(String botId, Player bot) {
    final currentPenalty = engine.calculateUniquePoints(bot.hand);

    var minOpponentCards = 99;
    for (final pid in _gameState.playerOrder) {
      if (pid == botId) continue;
      final p = _gameState.players[pid];
      if (p != null && p.status == PlayerStatus.active) {
        if (p.hand.length < minOpponentCards) {
          minOpponentCards = p.hand.length;
        }
      }
    }

    // Mit minimalen Minuspunkten (0–2) lieber sicher aussteigen statt ein Lama zu ziehen.
    if (currentPenalty <= 2) {
      return false;
    }

    // Droht ein Mitspieler sofort fertig zu werden (<= 2 Karten) und ist die eigene
    // Hand noch günstig (<= 5 Punkte), sichern wir das kleine Ergebnis per Ausstieg.
    if (minOpponentCards <= 2 && currentPenalty <= 5) {
      return false;
    }

    // Bereits sehr viele Karten und hohe unterschiedliche Werte -> Verlust begrenzen.
    if (bot.hand.length >= 8 && currentPenalty >= 18) {
      return false;
    }

    // Hohe Strafkarten auf der Hand (z. B. Lama / Pinkes Lama / Goldenes Lama >= 10 Pkt.)
    // -> Ziehen lohnt sich, um wieder ins Ablegen zu kommen.
    if (currentPenalty >= 10) {
      return true;
    }

    // Mittlerer Bereich (3..9 Punkte): bei kleiner Hand weiterziehen, bei großer Hand sichern.
    if (currentPenalty <= 4 && bot.hand.length <= 2) {
      return _random.nextDouble() < 0.35;
    }

    return bot.hand.length <= 5;
  }

  String _chipLabel(ChipType chipType) {
    switch (chipType) {
      case ChipType.pink:
        return 'pinken 20er';
      case ChipType.black:
        return 'schwarzen 10er';
      case ChipType.white:
        return 'weißen 1er';
    }
  }
}
