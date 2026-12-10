import 'package:flutter/foundation.dart';

import 'enums_and_chips.dart';
import 'room_views.dart';

/// Gemeinsame Sitzungs-Schnittstelle für Online-Multiplayer (`OnlineGameController`)
/// und lokales Offline-Spiel gegen KI-Bots (`OfflineBotGameController`).
abstract class GameSessionController extends ChangeNotifier {
  ClientRoomView? get roomState;
  bool get isConnected;
  bool get isConnecting;
  bool get isOfflineMode;
  String? get errorMessage;
  GameNotification? get latestNotification;
  String? get shareableInviteText;

  Future<void> startGame();
  Future<void> playCard(CardValue card);
  Future<void> drawCard();
  Future<void> fold();
  Future<void> discardChip(ChipType chipType);
  Future<void> exchangeChips({required ChipType from});
  Future<void> nextRound();
  Future<void> newGame();
  Future<void> leaveRoom();
  void clearError();
}
