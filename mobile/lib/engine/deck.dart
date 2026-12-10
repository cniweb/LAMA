import 'dart:math' as math;

import '../models/lama_models.dart';

const List<CardValue> classicCardValues = <CardValue>[
  CardValue.n1,
  CardValue.n2,
  CardValue.n3,
  CardValue.n4,
  CardValue.n5,
  CardValue.n6,
  CardValue.lama,
];

const int copiesPerCard = 8;
const int totalCards = 56;

/// Party Edition: 7x 1–6, je 1x Pluskarte 1+–6+, 7x Lama, 1x pinkes Lama (56 Karten).
const int partyBaseCopies = 7;
const int partyLlamaCopies = 7;

/// Crazy Edition: Party-Basis + 1x goldenes Lama + Skip/Gift je 2x, Draw-Two 4x (65 Karten).
const int crazyActionCopies = 2;
const int crazyDrawTwoCopies = 4;

const List<CardValue> _numberCards = <CardValue>[
  CardValue.n1,
  CardValue.n2,
  CardValue.n3,
  CardValue.n4,
  CardValue.n5,
  CardValue.n6,
];

const List<CardValue> _plusCards = <CardValue>[
  CardValue.plus1,
  CardValue.plus2,
  CardValue.plus3,
  CardValue.plus4,
  CardValue.plus5,
  CardValue.plus6,
];

List<CardValue> _createPartyBaseDeck() {
  final deck = <CardValue>[];
  for (final value in _numberCards) {
    for (var i = 0; i < partyBaseCopies; i++) {
      deck.add(value);
    }
  }
  deck.addAll(_plusCards);
  for (var i = 0; i < partyLlamaCopies; i++) {
    deck.add(CardValue.lama);
  }
  deck.add(CardValue.pinkLama);
  return deck;
}

/// Erzeugt das vollständige Kartendeck für die gewählte Spielvariante:
/// - `classic`: 56 Karten (8x 1–6, 8x Lama)
/// - `party`: 56 Karten (7x 1–6, 6x Pluskarten, 7x Lama, 1x Pinkes Lama)
/// - `crazy`: 65 Karten (Party-Basis + 1x Goldenes Lama, 2x Skip, 4x Draw-Two, 2x Gift)
List<CardValue> createDeck([GameVariant variant = GameVariant.classic]) {
  if (variant == GameVariant.party) {
    return _createPartyBaseDeck();
  }
  if (variant == GameVariant.crazy) {
    final deck = _createPartyBaseDeck();
    deck.add(CardValue.goldenLama);
    for (var i = 0; i < crazyActionCopies; i++) {
      deck.add(CardValue.skip);
    }
    for (var i = 0; i < crazyDrawTwoCopies; i++) {
      deck.add(CardValue.drawTwo);
    }
    for (var i = 0; i < crazyActionCopies; i++) {
      deck.add(CardValue.gift);
    }
    return deck;
  }

  final deck = <CardValue>[];
  for (final val in classicCardValues) {
    for (var i = 0; i < copiesPerCard; i++) {
      deck.add(val);
    }
  }
  return deck;
}

/// Mischt ein Deck per Fisher-Yates-Algorithmus ohne Mutation der Eingabeliste.
List<T> shuffleDeck<T>(List<T> deck, [math.Random? random]) {
  final rng = random ?? math.Random();
  final result = List<T>.of(deck);
  for (var i = result.length - 1; i > 0; i--) {
    final j = rng.nextInt(i + 1);
    final tmp = result[i];
    result[i] = result[j];
    result[j] = tmp;
  }
  return result;
}
