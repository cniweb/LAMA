import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:lama_mobile/engine/lama_engine.dart';
import 'package:lama_mobile/models/lama_models.dart';

GameState _setupRound({
  GameVariant variant = GameVariant.classic,
  List<String> playerIds = const <String>['p1', 'p2'],
}) {
  var state = createInitialGameState('LAMA', playerIds.first, variant);
  for (var i = 0; i < playerIds.length; i++) {
    state = addPlayerToRoom(state, playerIds[i], 'Spieler ${i + 1}');
  }
  return startRound(state, starterPlayerId: playerIds.first);
}

GameState _withHands(
  GameState state, {
  required Map<String, List<CardValue>> hands,
  List<CardValue>? discardPile,
  List<CardValue>? drawPile,
  int? turnIndex,
  Map<String, ChipCount>? chips,
}) {
  final updatedPlayers = Map<String, Player>.of(state.players);
  for (final entry in hands.entries) {
    final p = updatedPlayers[entry.key]!;
    final c = chips?[entry.key] ?? p.chips;
    updatedPlayers[entry.key] = p.copyWith(
      hand: List<CardValue>.of(entry.value),
      chips: c,
      totalScore: c.totalPoints,
    );
  }
  if (chips != null) {
    for (final entry in chips.entries) {
      if (!hands.containsKey(entry.key)) {
        final p = updatedPlayers[entry.key]!;
        updatedPlayers[entry.key] = p.copyWith(
          chips: entry.value,
          totalScore: entry.value.totalPoints,
        );
      }
    }
  }
  return state.copyWith(
    players: updatedPlayers,
    discardPile: discardPile ?? state.discardPile,
    drawPile: drawPile ?? state.drawPile,
    turnIndex: turnIndex ?? state.turnIndex,
  );
}

void main() {
  group('CardValue & Domain Models JSON Wire Contract', () {
    test('serialisiert Zahlen 1..6 als int und Sonderkarten als String', () {
      expect(CardValue.n1.toJson(), equals(1));
      expect(CardValue.n1.toJson(), isA<int>());
      expect(CardValue.n6.toJson(), equals(6));
      expect(CardValue.n6.toJson(), isA<int>());
      expect(CardValue.lama.toJson(), equals('L'));
      expect(CardValue.plus1.toJson(), equals('1+'));
      expect(CardValue.plus6.toJson(), equals('6+'));
      expect(CardValue.pinkLama.toJson(), equals('PL'));
      expect(CardValue.goldenLama.toJson(), equals('GL'));
      expect(CardValue.skip.toJson(), equals('SK'));
      expect(CardValue.drawTwo.toJson(), equals('D2'));
      expect(CardValue.gift.toJson(), equals('GF'));

      for (final card in CardValue.values) {
        final wire = card.toJson();
        expect(CardValue.fromJson(wire), equals(card));
        // JSON-Encode/Decode-Roundtrip
        final decoded = jsonDecode(jsonEncode(wire));
        expect(CardValue.fromJson(decoded), equals(card));
      }

      // Akzeptiert auch String '1'..'6' als Fallback
      expect(CardValue.fromJson('1'), equals(CardValue.n1));
      expect(CardValue.fromJson('6'), equals(CardValue.n6));
      expect(() => CardValue.fromJson('INVALID'), throwsFormatException);
      expect(() => CardValue.fromJson(7), throwsFormatException);
    });

    test('CardValue-Prädikate, baseNumber, penaltyPoints und shortLabel', () {
      expect(CardValue.n4.baseNumber, 4);
      expect(CardValue.plus4.baseNumber, 4);
      expect(CardValue.plus4.isPlusCard, isTrue);
      expect(CardValue.n4.isPlusCard, isFalse);

      expect(CardValue.lama.isLlamaGroup, isTrue);
      expect(CardValue.pinkLama.isLlamaGroup, isTrue);
      expect(CardValue.goldenLama.isLlamaGroup, isTrue);
      expect(CardValue.pinkLama.isPinkLama, isTrue);
      expect(CardValue.goldenLama.isGoldenLama, isTrue);

      expect(CardValue.skip.isActionCard, isTrue);
      expect(CardValue.drawTwo.isActionCard, isTrue);
      expect(CardValue.gift.isActionCard, isTrue);
      expect(CardValue.goldenLama.isActionCard, isFalse);
      expect(CardValue.lama.isActionCard, isFalse);

      expect(CardValue.goldenLama.penaltyPoints, 30);
      expect(CardValue.pinkLama.penaltyPoints, 20);
      expect(CardValue.lama.penaltyPoints, 10);
      expect(CardValue.plus6.penaltyPoints, 6);
      expect(CardValue.skip.penaltyPoints, 0);
      expect(CardValue.drawTwo.penaltyPoints, 0);
      expect(CardValue.gift.penaltyPoints, 0);
      expect(CardValue.drawTwo.shortLabel, '+2');
    });

    test('ClientRoomView vollständiger JSON-Roundtrip', () {
      var state = _setupRound(
        variant: GameVariant.crazy,
        playerIds: <String>['p1', 'p2', 'p3'],
      );
      state = _withHands(
        state,
        discardPile: <CardValue>[CardValue.n3],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.n4],
          'p2': <CardValue>[CardValue.goldenLama, CardValue.n2],
          'p3': <CardValue>[CardValue.skip, CardValue.plus5],
        },
        chips: <String, ChipCount>{
          'p1': const ChipCount(white: 2, black: 1, pink: 1),
        },
      );
      state = playCard(state, 'p1', CardValue.n4);
      state = discardBonusChip(state, 'p1', ChipType.pink);

      final view = filterStateForClient(state, 'p1');
      final rawJson =
          jsonDecode(jsonEncode(view.toJson())) as Map<String, dynamic>;
      final restored = ClientRoomView.fromJson(rawJson);

      expect(restored.roomCode, equals('LAMA'));
      expect(restored.variant, equals(GameVariant.crazy));
      expect(restored.phase, equals(GamePhase.roundSummary));
      expect(restored.myPlayer.chips,
          equals(const ChipCount(white: 2, black: 1, pink: 0)));
      expect(restored.myPlayer.totalScore, equals(12));
      expect(restored.lastRoundSummary, isNotNull);
      expect(
        restored.lastRoundSummary!.first.bonusChipReturned,
        equals(ChipType.pink),
      );
      expect(restored.opponents.length, equals(2));
    });
  });

  group('Deck-Erzeugung (Classic, Party, Crazy)', () {
    test('Classic erzeugt 56 Karten (je 8x 1–6 und Lama)', () {
      final deck = createDeck(GameVariant.classic);
      expect(deck.length, 56);
      expect(deck.where((c) => c == CardValue.n1).length, 8);
      expect(deck.where((c) => c == CardValue.n6).length, 8);
      expect(deck.where((c) => c == CardValue.lama).length, 8);
    });

    test('Party Edition erzeugt 56 Karten (7x 1–6, 6 Plus, 7 Lama, 1 PL)', () {
      final deck = createDeck(GameVariant.party);
      expect(deck.length, 56);
      for (final c in <CardValue>[
        CardValue.n1,
        CardValue.n2,
        CardValue.n3,
        CardValue.n4,
        CardValue.n5,
        CardValue.n6,
      ]) {
        expect(deck.where((x) => x == c).length, 7);
      }
      expect(deck.where(isPlusCard).length, 6);
      expect(deck.where((c) => c == CardValue.lama).length, 7);
      expect(deck.where((c) => c == CardValue.pinkLama).length, 1);
    });

    test('Crazy Edition erzeugt 65 Karten (Party + 1 GL + 2 SK + 4 D2 + 2 GF)',
        () {
      final deck = createDeck(GameVariant.crazy);
      expect(deck.length, 65);
      expect(deck.where((c) => c == CardValue.goldenLama).length, 1);
      expect(deck.where((c) => c == CardValue.skip).length, crazyActionCopies);
      expect(
        deck.where((c) => c == CardValue.drawTwo).length,
        crazyDrawTwoCopies,
      );
      expect(deck.where((c) => c == CardValue.gift).length, crazyActionCopies);
    });
  });

  group('Legeregeln (canPlayCard)', () {
    test('Klassik: gleicher Wert, +1, 6->Lama, Lama->1', () {
      expect(canPlayCard(CardValue.n1, CardValue.n1), isTrue);
      expect(canPlayCard(CardValue.n1, CardValue.n2), isTrue);
      expect(canPlayCard(CardValue.n1, CardValue.n3), isFalse);
      expect(canPlayCard(CardValue.n6, CardValue.n6), isTrue);
      expect(canPlayCard(CardValue.n6, CardValue.lama), isTrue);
      expect(canPlayCard(CardValue.n6, CardValue.n1), isFalse);
      expect(canPlayCard(CardValue.lama, CardValue.lama), isTrue);
      expect(canPlayCard(CardValue.lama, CardValue.n1), isTrue);
      expect(canPlayCard(CardValue.lama, CardValue.n2), isFalse);
    });

    test('Party: Pluskarten und Pinkes Lama', () {
      expect(canPlayCard(CardValue.n2, CardValue.plus3), isTrue);
      expect(canPlayCard(CardValue.n2, CardValue.plus2), isTrue);
      expect(canPlayCard(CardValue.n2, CardValue.plus4), isFalse);
      expect(canPlayCard(CardValue.plus3, CardValue.n4), isTrue);
      expect(canPlayCard(CardValue.plus6, CardValue.lama), isTrue);

      // Pinkes Lama passt immer; darauf nur Lama oder 1 / 1+
      expect(canPlayCard(CardValue.n4, CardValue.pinkLama), isTrue);
      expect(canPlayCard(CardValue.pinkLama, CardValue.lama), isTrue);
      expect(canPlayCard(CardValue.pinkLama, CardValue.n1), isTrue);
      expect(canPlayCard(CardValue.pinkLama, CardValue.plus1), isTrue);
      expect(canPlayCard(CardValue.pinkLama, CardValue.n2), isFalse);
      expect(canPlayCard(CardValue.pinkLama, CardValue.pinkLama), isTrue);
    });

    test('Crazy: Goldenes Lama und Aktionskarten (Joker + Reset)', () {
      expect(canPlayCard(CardValue.n3, CardValue.goldenLama), isTrue);
      expect(canPlayCard(CardValue.pinkLama, CardValue.goldenLama), isTrue);
      expect(canPlayCard(CardValue.goldenLama, CardValue.n5), isTrue);
      expect(canPlayCard(CardValue.goldenLama, CardValue.lama), isTrue);

      for (final action in <CardValue>[
        CardValue.skip,
        CardValue.drawTwo,
        CardValue.gift,
      ]) {
        expect(canPlayCard(CardValue.n4, action), isTrue);
        expect(canPlayCard(CardValue.lama, action), isTrue);
        expect(canPlayCard(action, CardValue.n5), isTrue);
        expect(canPlayCard(action, CardValue.lama), isTrue);
      }
    });
  });

  group('Wertung & Chips (calculateUniquePoints, pointsToChips, Tausch)', () {
    test('Einmaligkeitsprinzip inkl. GL(30) > PL(20) > L(10) nicht-additiv',
        () {
      expect(
        calculateUniquePoints(<CardValue>[
          CardValue.n4,
          CardValue.n4,
          CardValue.plus4,
        ]),
        equals(4),
      );
      expect(
        calculateUniquePoints(<CardValue>[CardValue.lama, CardValue.lama]),
        equals(10),
      );
      expect(
        calculateUniquePoints(<CardValue>[CardValue.lama, CardValue.pinkLama]),
        equals(20),
      );
      expect(
        calculateUniquePoints(<CardValue>[
          CardValue.goldenLama,
          CardValue.pinkLama,
          CardValue.lama,
        ]),
        equals(30),
      );
      expect(
        calculateUniquePoints(<CardValue>[
          CardValue.goldenLama,
          CardValue.n2,
          CardValue.n3,
          CardValue.skip,
          CardValue.drawTwo,
          CardValue.gift,
        ]),
        equals(35),
      );
      expect(
        calculateUniquePoints(<CardValue>[
          CardValue.skip,
          CardValue.drawTwo,
          CardValue.gift,
        ]),
        equals(0),
      );
    });

    test('pointsToChips und exchangeChipsUp in Classic vs. Party/Crazy', () {
      expect(
        pointsToChips(29, GameVariant.classic),
        equals(const ChipCount(white: 9, black: 2, pink: 0)),
      );
      expect(
        pointsToChips(31, GameVariant.party),
        equals(const ChipCount(white: 1, black: 1, pink: 1)),
      );
      expect(
        pointsToChips(30, GameVariant.crazy),
        equals(const ChipCount(white: 0, black: 1, pink: 1)),
      );

      var party = _setupRound(variant: GameVariant.party);
      party = _withHands(
        party,
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.n1],
          'p2': <CardValue>[CardValue.n2],
        },
        chips: <String, ChipCount>{
          'p1': const ChipCount(white: 10, black: 1, pink: 0),
        },
      );
      party = exchangeChipsUp(party, 'p1', ChipType.white);
      expect(party.players['p1']!.chips,
          equals(const ChipCount(white: 0, black: 2, pink: 0)));
      party = exchangeChipsUp(party, 'p1', ChipType.black);
      expect(party.players['p1']!.chips,
          equals(const ChipCount(white: 0, black: 0, pink: 1)));
      expect(party.players['p1']!.totalScore, equals(20));

      var classic = _setupRound(variant: GameVariant.classic);
      classic = _withHands(
        classic,
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.n1],
          'p2': <CardValue>[CardValue.n2],
        },
        chips: <String, ChipCount>{
          'p1': const ChipCount(white: 0, black: 2, pink: 0),
        },
      );
      expect(
        () => exchangeChipsUp(classic, 'p1', ChipType.black),
        throwsA(isA<LamaGameException>()),
      );
    });
  });

  group('Solo-Endspurt, Plus-Extra-Zug & Crazy-Aktionskarten', () {
    test('Solo-Endspurt sperrt Nachziehen und doppelte Solo-Gruppen (inkl. Plus)',
        () {
      var state = _setupRound(variant: GameVariant.party);
      state = _withHands(
        state,
        turnIndex: 0,
        discardPile: <CardValue>[CardValue.n2],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.n1],
          'p2': <CardValue>[CardValue.plus3, CardValue.n3, CardValue.n4],
        },
      );

      state = foldPlayer(state, 'p1');
      expect(isSoloEndspurt(state), isTrue);
      expect(
        () => drawCard(state, 'p2'),
        throwsA(
          isA<LamaGameException>().having(
            (e) => e.message,
            'message',
            contains('Solo-Endspurt'),
          ),
        ),
      );

      // Plus-3 gibt Extra-Zug und sperrt Basiswert 3 im Solo-Endspurt
      state = playCard(state, 'p2', CardValue.plus3);
      expect(state.turnIndex, 1);
      expect(
        () => playCard(state, 'p2', CardValue.n3),
        throwsA(
          isA<LamaGameException>().having(
            (e) => e.message,
            'message',
            contains('bereits abgelegt'),
          ),
        ),
      );

      final view = filterStateForClient(state, 'p2');
      expect(view.myPlayer.validPlays, isNot(contains(CardValue.n3)));
      expect(view.myPlayer.validPlays, contains(CardValue.n4));
    });

    test('Skip überspringt nächsten aktiven Spieler; bei 2 Spielern Extra-Zug',
        () {
      var state3 = _setupRound(
        variant: GameVariant.crazy,
        playerIds: <String>['p1', 'p2', 'p3'],
      );
      state3 = _withHands(
        state3,
        turnIndex: 0,
        discardPile: <CardValue>[CardValue.n3],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.skip, CardValue.n2],
          'p2': <CardValue>[CardValue.n1],
          'p3': <CardValue>[CardValue.n4],
        },
      );
      state3 = playCard(state3, 'p1', CardValue.skip);
      expect(state3.playerOrder[state3.turnIndex], equals('p3'));

      var state2 = _setupRound(
        variant: GameVariant.crazy,
        playerIds: <String>['p1', 'p2'],
      );
      state2 = _withHands(
        state2,
        turnIndex: 0,
        discardPile: <CardValue>[CardValue.n3],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.skip, CardValue.n2],
          'p2': <CardValue>[CardValue.n1],
        },
      );
      state2 = playCard(state2, 'p1', CardValue.skip);
      expect(state2.playerOrder[state2.turnIndex], equals('p1'));
    });

    test('Draw-Two zieht best-effort bis zu 2 Karten und verpufft im Solo', () {
      var state = _setupRound(
        variant: GameVariant.crazy,
        playerIds: <String>['p1', 'p2', 'p3'],
      );
      state = _withHands(
        state,
        turnIndex: 0,
        discardPile: <CardValue>[CardValue.n3],
        drawPile: <CardValue>[CardValue.n5], // nur 1 Karte im Stapel
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.drawTwo, CardValue.n2],
          'p2': <CardValue>[CardValue.n1],
          'p3': <CardValue>[CardValue.n4],
        },
      );
      state = playCard(state, 'p1', CardValue.drawTwo);
      expect(state.players['p2']!.hand.length, 2);
      expect(state.drawPile, isEmpty);
      expect(state.playerOrder[state.turnIndex], equals('p3'));

      // Im Solo-Endspurt verpufft Draw-Two
      var solo = _setupRound(
        variant: GameVariant.crazy,
        playerIds: <String>['p1', 'p2'],
      );
      solo = _withHands(
        solo,
        turnIndex: 1,
        discardPile: <CardValue>[CardValue.n3],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.drawTwo, CardValue.n2],
          'p2': <CardValue>[CardValue.n1],
        },
      );
      solo = foldPlayer(solo, 'p2');
      final drawPileBefore = solo.drawPile.length;
      solo = playCard(solo, 'p1', CardValue.drawTwo);
      expect(solo.drawPile.length, equals(drawPileBefore));
      expect(solo.players['p2']!.foldedHand, equals(<CardValue>[CardValue.n1]));
    });

    test('Gift verschenkt höchste Handkarte an aktiven Spieler mit wenigsten Karten',
        () {
      var state = _setupRound(
        variant: GameVariant.crazy,
        playerIds: <String>['p1', 'p2', 'p3'],
      );
      state = _withHands(
        state,
        turnIndex: 0,
        discardPile: <CardValue>[CardValue.n3],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.gift, CardValue.goldenLama, CardValue.n2],
          'p2': <CardValue>[CardValue.n1, CardValue.n1],
          'p3': <CardValue>[CardValue.n4],
        },
      );

      state = playCard(state, 'p1', CardValue.gift);
      expect(state.players['p3']!.hand, contains(CardValue.goldenLama));
      expect(state.players['p1']!.hand, equals(<CardValue>[CardValue.n2]));

      // Gleichstand: nächster in Zugreihenfolge gewinnt
      var tie = _setupRound(
        variant: GameVariant.crazy,
        playerIds: <String>['p1', 'p2', 'p3'],
      );
      tie = _withHands(
        tie,
        turnIndex: 0,
        discardPile: <CardValue>[CardValue.n3],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.gift, CardValue.n6],
          'p2': <CardValue>[CardValue.n1],
          'p3': <CardValue>[CardValue.n4],
        },
      );
      tie = playCard(tie, 'p1', CardValue.gift);
      expect(tie.players['p2']!.hand.length, 2);
      expect(tie.players['p3']!.hand.length, 1);
    });
  });

  group('§6.15 Rundenstarter & §6.20 Bonus-Chip-Guard', () {
    test('Leer-Spieler beginnt nächste Runde vor Erst-Aussteiger; sonst Erst-Aussteiger',
        () {
      var state = _setupRound(playerIds: <String>['p1', 'p2', 'p3']);
      state = _withHands(
        state,
        turnIndex: 0,
        discardPile: <CardValue>[CardValue.n2],
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.n1],
          'p2': <CardValue>[CardValue.n3],
          'p3': <CardValue>[CardValue.n5],
        },
      );
      state = foldPlayer(state, 'p1');
      state = playCard(state, 'p2', CardValue.n3);
      expect(state.lastRoundFinisherId, equals('p2'));
      final next = startNextRound(state);
      expect(next.playerOrder[next.turnIndex], equals('p2'));

      // Alle steigen aus -> Erst-Aussteiger startet
      var allFold = _setupRound(playerIds: <String>['p1', 'p2', 'p3']);
      allFold = foldPlayer(allFold, 'p1');
      allFold = foldPlayer(allFold, 'p2');
      allFold = foldPlayer(allFold, 'p3');
      expect(allFold.lastRoundFinisherId, equals('p1'));
      final nextAfterFold = startNextRound(allFold);
      expect(nextAfterFold.playerOrder[nextAfterFold.turnIndex], equals('p1'));
    });

    test('pendingChipDiscardPlayerId sperrt alle Züge mit Rundenende-Meldung',
        () {
      for (final variant in GameVariant.values) {
        var state = _setupRound(
          variant: variant,
          playerIds: <String>['p1', 'p2', 'p3'],
        );
        state = _withHands(
          state,
          turnIndex: 0,
          discardPile: <CardValue>[CardValue.n3],
          hands: <String, List<CardValue>>{
            'p1': <CardValue>[CardValue.n4],
            'p2': <CardValue>[CardValue.n1, CardValue.n2],
            'p3': <CardValue>[CardValue.n5, CardValue.n6],
          },
          chips: <String, ChipCount>{
            'p1': const ChipCount(white: 3),
          },
        );

        state = playCard(state, 'p1', CardValue.n4);
        expect(state.phase, equals(GamePhase.inRound));
        expect(state.pendingChipDiscardPlayerId, equals('p1'));

        for (final pid in <String>['p1', 'p2', 'p3']) {
          expect(
            () => playCard(state, pid, CardValue.n1),
            throwsA(
              isA<LamaGameException>().having(
                (e) => e.message,
                'message',
                contains('Runde ist beendet'),
              ),
            ),
          );
          expect(
            () => drawCard(state, pid),
            throwsA(
              isA<LamaGameException>().having(
                (e) => e.message,
                'message',
                contains('Runde ist beendet'),
              ),
            ),
          );
          expect(
            () => foldPlayer(state, pid),
            throwsA(
              isA<LamaGameException>().having(
                (e) => e.message,
                'message',
                contains('Runde ist beendet'),
              ),
            ),
          );

          final view = filterStateForClient(state, pid);
          expect(view.myPlayer.isTurn, isFalse);
          expect(view.myPlayer.validPlays, isEmpty);
          expect(view.myPlayer.canDraw, isFalse);
          expect(view.myPlayer.canFold, isFalse);
        }

        state = discardBonusChip(state, 'p1', ChipType.white);
        expect(state.pendingChipDiscardPlayerId, isNull);
        expect(state.phase, equals(GamePhase.roundSummary));
        expect(state.players['p1']!.chips.white, equals(2));
      }
    });
  });

  group('OfflineBotGameController – KI-Spielfluss & Lifecycle', () {
    test('startet Lobby mit benannten Bots, teilt 6 Karten aus und wickelt Bot-Züge bis Rundenende ab',
        () async {
      final controller = OfflineBotGameController(
        playerName: 'Alex',
        variant: GameVariant.crazy,
        botCount: 3,
        botThinkDelay: const Duration(milliseconds: 1),
        random: math.Random(42),
      );

      expect(controller.isOfflineMode, isTrue);
      expect(controller.isConnected, isTrue);
      expect(controller.roomState, isNotNull);
      expect(controller.roomState!.phase, equals(GamePhase.lobby));
      expect(controller.roomState!.myPlayer.name, equals('Alex'));
      expect(controller.roomState!.opponents.length, equals(3));
      expect(
        controller.roomState!.opponents.map((o) => o.name).toList(),
        equals(<String>['Alpaka Anna', 'Lama Leo', 'Vicuña Vicky']),
      );

      await controller.startGame();
      expect(controller.roomState!.phase, equals(GamePhase.inRound));
      expect(controller.roomState!.myPlayer.hand.length, equals(6));
      expect(controller.roomState!.myPlayer.isTurn, isTrue);

      // Mensch steigt aus -> die 3 KI-Bots spielen den gesamten Durchgang selbstständig zu Ende!
      await controller.fold();
      expect(controller.roomState!.myPlayer.status, equals(PlayerStatus.folded));

      // Warten, bis die Bots (mit 1ms Delay) den Durchgang komplett abgerechnet haben.
      final deadline = DateTime.now().add(const Duration(seconds: 3));
      while (controller.roomState!.phase == GamePhase.inRound &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }

      expect(
        controller.roomState!.phase,
        isIn(<GamePhase>[GamePhase.roundSummary, GamePhase.gameOver]),
      );
      expect(controller.roomState!.pendingChipDiscardPlayerId, isNull);
      expect(controller.roomState!.lastRoundSummary, isNotNull);
      expect(controller.roomState!.lastRoundSummary!.length, equals(4));

      if (controller.roomState!.phase == GamePhase.roundSummary) {
        await controller.nextRound();
        expect(controller.roomState!.roundNumber, equals(2));
      }

      await controller.leaveRoom();
      expect(controller.roomState, isNull);
      expect(controller.isConnected, isFalse);
      controller.dispose();
    });

    test('removePlayerFromGame deckt §6.15 Kantenfälle ab (Host-Wechsel, TurnIndex, Bonus-Auflösung, <2 Lobby)',
        () {
      var state = _setupRound(playerIds: <String>['p1', 'p2', 'p3']);
      state = _withHands(
        state,
        turnIndex: 1, // p2 am Zug
        hands: <String, List<CardValue>>{
          'p1': <CardValue>[CardValue.n1],
          'p2': <CardValue>[CardValue.n2],
          'p3': <CardValue>[CardValue.n3],
        },
        chips: <String, ChipCount>{
          'p3': const ChipCount(white: 4, black: 1),
        },
      );

      // p1 (Host, vor turnIndex) verlässt -> Host wird p2, turnIndex rückt von 1 auf 0 (weiterhin p2)
      state = removePlayerFromGame(state, 'p1');
      expect(state.hostId, equals('p2'));
      expect(state.playerOrder, equals(<String>['p2', 'p3']));
      expect(state.playerOrder[state.turnIndex], equals('p2'));

      // p2 verlässt -> nur noch p3 (< 2 Spieler) -> zurück in LOBBY, Chips bleiben erhalten!
      state = removePlayerFromGame(state, 'p2');
      expect(state.phase, equals(GamePhase.lobby));
      expect(state.players['p3']!.chips,
          equals(const ChipCount(white: 4, black: 1)));
      expect(state.players['p3']!.totalScore, equals(14));
      expect(state.players['p3']!.hand, isEmpty);
    });
  });
}
