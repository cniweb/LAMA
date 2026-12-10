import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/network/lama_network.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class _FakeWebSocketSink extends Fake implements WebSocketSink {
  final List<dynamic> rawSent = <dynamic>[];
  final Completer<void> _doneCompleter = Completer<void>();
  final Future<void> Function() _onClientClose;

  bool isClosed = false;
  int? closeCode;
  String? closeReason;

  _FakeWebSocketSink(this._onClientClose);

  @override
  void add(dynamic data) {
    if (isClosed) {
      throw StateError('Cannot add to closed WebSocketSink');
    }
    rawSent.add(data);
  }

  @override
  void addError(Object error, [StackTrace? stackTrace]) {}

  @override
  Future<dynamic> addStream(Stream<dynamic> stream) async {
    await for (final event in stream) {
      add(event);
    }
  }

  @override
  Future<dynamic> close([int? closeCode, String? closeReason]) async {
    if (isClosed) {
      return;
    }
    isClosed = true;
    this.closeCode = closeCode;
    this.closeReason = closeReason;
    await _onClientClose();
    if (!_doneCompleter.isCompleted) {
      _doneCompleter.complete();
    }
  }

  @override
  Future<dynamic> get done => _doneCompleter.future;
}

class _FakeWebSocketChannel extends Fake implements WebSocketChannel {
  final StreamController<dynamic> _incoming = StreamController<dynamic>();
  final Completer<void> _readyCompleter = Completer<void>();
  late final _FakeWebSocketSink _sink;

  _FakeWebSocketChannel({bool autoReady = true}) {
    _sink = _FakeWebSocketSink(() async {
      if (!_incoming.isClosed) {
        await _incoming.close();
      }
    });
    if (autoReady) {
      _readyCompleter.complete();
    }
  }

  @override
  Stream<dynamic> get stream => _incoming.stream;

  @override
  WebSocketSink get sink => _sink;

  @override
  Future<void> get ready => _readyCompleter.future;

  @override
  int? get closeCode => _sink.closeCode;

  @override
  String? get closeReason => _sink.closeReason;

  @override
  String? get protocol => null;

  List<Map<String, dynamic>> get sentJsonMessages => _sink.rawSent
      .map(
        (raw) =>
            Map<String, dynamic>.from(jsonDecode(raw as String) as Map),
      )
      .toList();

  void completeReady() {
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.complete();
    }
  }

  void failReady(Object error) {
    if (!_readyCompleter.isCompleted) {
      _readyCompleter.completeError(error);
    }
  }

  void emitServerJson(Map<String, dynamic> payload) {
    _incoming.add(jsonEncode(payload));
  }

  void emitServerError(Object error) {
    _incoming.addError(error);
  }

  Future<void> closeFromServer() async {
    if (!_incoming.isClosed) {
      await _incoming.close();
    }
  }
}

Map<String, dynamic> _sampleRoomViewJson({
  String roomCode = 'ABCD',
  String variant = 'crazy',
  String phase = 'IN_ROUND',
}) {
  return <String, dynamic>{
    'roomCode': roomCode,
    'hostId': 'sid-host',
    'variant': variant,
    'isHost': true,
    'phase': phase,
    'roundNumber': 2,
    'myPlayer': <String, dynamic>{
      'id': 'sid-host',
      'name': 'Alex',
      'chips': <String, dynamic>{'white': 3, 'black': 1, 'pink': 1},
      'totalScore': 33,
      'hand': <dynamic>[1, 4, '4+', 'L', 'PL', 'GL', 'D2'],
      'status': 'ACTIVE',
      'isTurn': true,
      'validPlays': <dynamic>[4, '4+', 'PL', 'GL', 'D2'],
      'canDraw': true,
      'canFold': true,
    },
    'opponents': <Map<String, dynamic>>[
      <String, dynamic>{
        'id': 'sid-2',
        'name': 'Mila',
        'chips': <String, dynamic>{'white': 2, 'black': 0, 'pink': 0},
        'totalScore': 2,
        'cardCount': 5,
        'status': 'ACTIVE',
        'connected': true,
        'isTurn': false,
      },
    ],
    'topDiscardCard': 3,
    'discardPileCount': 4,
    'drawPileCount': 38,
    'isSoloEndspurt': false,
    'soloDiscardedValues': null,
    'pendingChipDiscardPlayerId': null,
    'lastRoundSummary': null,
    'winners': null,
  };
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('parseRoomCodeFromInput', () {
    test('extrahiert 4-stellige Direkt-Codes unabhängig von Groß-/Kleinschreibung', () {
      expect(parseRoomCodeFromInput('abcd'), 'ABCD');
      expect(parseRoomCodeFromInput('ABCD'), 'ABCD');
      expect(parseRoomCodeFromInput('  x7k9  '), 'X7K9');
      expect(parseRoomCodeFromInput('2345'), '2345');
    });

    test('extrahiert Raum-Codes aus Web-Einladungs-URLs und Share-Texten', () {
      expect(
        parseRoomCodeFromInput('https://lama.haeussler.name/?room=abcd'),
        'ABCD',
      );
      expect(
        parseRoomCodeFromInput(
          'http://localhost:8787/?room=k9p2&variant=party',
        ),
        'K9P2',
      );
      expect(
        parseRoomCodeFromInput('https://example.com/play?code=m4n8'),
        'M4N8',
      );
      expect(
        parseRoomCodeFromInput('https://example.com/#/?room=z3y4'),
        'Z3Y4',
      );
      expect(
        parseRoomCodeFromInput(
          'Spiel mit mir L.A.M.A.! 🦙\nRaum-Code: W8Q2\nhttps://lama.haeussler.name/?room=W8Q2',
        ),
        'W8Q2',
      );
    });

    test('extrahiert Raum-Codes aus lama:// Deep-Links', () {
      expect(parseRoomCodeFromInput('lama://room/ABCD'), 'ABCD');
      expect(parseRoomCodeFromInput('lama://room/abcd/'), 'ABCD');
      expect(parseRoomCodeFromInput('lama://room?code=ABCD'), 'ABCD');
      expect(parseRoomCodeFromInput('lama://room?room=q7w8'), 'Q7W8');
      expect(parseRoomCodeFromInput('lama://k4m9'), 'K4M9');
    });

    test('lehnt ungültige Eingaben sauber mit null ab', () {
      expect(parseRoomCodeFromInput(''), isNull);
      expect(parseRoomCodeFromInput('   '), isNull);
      expect(parseRoomCodeFromInput('ABC'), isNull);
      expect(parseRoomCodeFromInput('ABCDE'), isNull);
      expect(parseRoomCodeFromInput('AB-D'), isNull);
      expect(
        parseRoomCodeFromInput('https://lama.haeussler.name/?room=TOOLONG'),
        isNull,
      );
      expect(parseRoomCodeFromInput('lama://room'), isNull);
      expect(parseRoomCodeFromInput('lama://room/12'), isNull);
    });
  });

  group('ServerConfigStore', () {
    test('generiert und persistiert UUID v4 sessionId sowie Server-URL & Spielernamen', () async {
      SharedPreferences.setMockInitialValues(<String, Object>{});

      final store1 = await ServerConfigStore.load();
      final uuidV4Regex = RegExp(
        r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$',
      );
      expect(uuidV4Regex.hasMatch(store1.sessionId), isTrue);
      expect(store1.playerName, isEmpty);

      await store1.setServerBaseUrl('https://lama.haeussler.name///');
      await store1.setPlayerName('  Alex  ');

      expect(store1.serverBaseUrl, 'https://lama.haeussler.name');
      expect(store1.playerName, 'Alex');

      // Zweiter Load muss exakt dieselbe sessionId und gespeicherte Werte liefern
      final store2 = await ServerConfigStore.load();
      expect(store2.sessionId, store1.sessionId);
      expect(store2.serverBaseUrl, 'https://lama.haeussler.name');
      expect(store2.playerName, 'Alex');
    });

    test('bietet Presets für Cloudflare, Android-Emulator und iOS-Simulator', () {
      final urls =
          ServerConfigStore.serverPresets.map((p) => p.url).toList();
      expect(urls, contains('https://lama.haeussler.name'));
      expect(urls, contains('http://10.0.2.2:8787'));
      expect(urls, contains('http://localhost:8787'));
      expect(
        ServerConfigStore.defaultServerBaseUrl(),
        'https://lama.haeussler.name',
      );
    });
  });

  group('LamaApiClient', () {
    test('konvertiert http -> ws und https -> wss mit exakten Query-Parametern', () {
      final localClient = LamaApiClient(baseUrl: 'http://10.0.2.2:8787/');
      final wsUri = localClient.buildWebSocketUri(
        roomCode: 'abcd',
        sessionId: 'sid-123',
        playerName: 'Alex',
        variant: GameVariant.party,
      );

      expect(wsUri.scheme, 'ws');
      expect(wsUri.host, '10.0.2.2');
      expect(wsUri.port, 8787);
      expect(wsUri.path, '/api/room/ABCD/ws');
      expect(wsUri.queryParameters, <String, String>{
        'sessionId': 'sid-123',
        'playerName': 'Alex',
        'roomCode': 'ABCD',
        'variant': 'party',
      });

      final prodClient = LamaApiClient(baseUrl: 'https://lama.haeussler.name/');
      final wssUri = prodClient.buildWebSocketUri(
        roomCode: 'k9m2',
        sessionId: 'sid-999',
        playerName: 'Mila',
        variant: GameVariant.crazy,
      );

      expect(wssUri.scheme, 'wss');
      expect(wssUri.host, 'lama.haeussler.name');
      expect(wssUri.hasPort, isFalse);
      expect(wssUri.path, '/api/room/K9M2/ws');
      expect(wssUri.queryParameters['variant'], 'crazy');
    });

    test('createRoom sendet POST /api/room/create mit Variante und liest roomCode (HTTP 201)', () async {
      late http.Request capturedRequest;
      final mockHttp = MockClient((request) async {
        capturedRequest = request;
        return http.Response(
          jsonEncode(<String, dynamic>{
            'roomCode': 'w7k4',
            'variant': 'crazy',
          }),
          201,
          headers: const <String, String>{'content-type': 'application/json'},
        );
      });

      final client = LamaApiClient(
        baseUrl: 'https://lama.haeussler.name/',
        httpClient: mockHttp,
      );
      final roomCode = await client.createRoom(variant: GameVariant.crazy);

      expect(roomCode, 'W7K4');
      expect(capturedRequest.method, 'POST');
      expect(
        capturedRequest.url.toString(),
        'https://lama.haeussler.name/api/room/create',
      );
      expect(
        jsonDecode(capturedRequest.body),
        <String, dynamic>{'variant': 'crazy'},
      );
    });

    test('createRoom liefert verständliche deutsche Fehlermeldungen bei HTTP-Fehler & Timeout', () async {
      final error500Client = LamaApiClient(
        baseUrl: 'https://lama.haeussler.name',
        httpClient: MockClient((_) async => http.Response('Internal Error', 500)),
      );
      await expectLater(
        () => error500Client.createRoom(variant: GameVariant.classic),
        throwsA(
          isA<LamaApiException>()
              .having((e) => e.statusCode, 'statusCode', 500)
              .having(
                (e) => e.message,
                'message',
                contains('Serverfehler'),
              ),
        ),
      );

      final timeoutClient = LamaApiClient(
        baseUrl: 'https://lama.haeussler.name',
        requestTimeout: const Duration(milliseconds: 20),
        httpClient: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 100));
          return http.Response('{}', 201);
        }),
      );
      await expectLater(
        () => timeoutClient.createRoom(variant: GameVariant.party),
        throwsA(
          isA<LamaApiException>().having(
            (e) => e.message,
            'message',
            contains('Zeitüberschreitung'),
          ),
        ),
      );
    });
  });

  group('OnlineGameController', () {
    test('sendet JOIN_ROOM und verarbeitet STATE_UPDATE, PLAY_CARD (int vs String), EXCHANGE_CHIPS, ERROR, NOTIFICATION, LEAVE_ROOM', () async {
      Uri? connectedUri;
      late _FakeWebSocketChannel channel;

      final controller = OnlineGameController(
        serverBaseUrl: 'https://lama.haeussler.name/',
        roomCode: 'abcd',
        playerName: 'Alex',
        sessionId: 'sid-host',
        variant: GameVariant.crazy,
        channelFactory: (uri) {
          connectedUri = uri;
          channel = _FakeWebSocketChannel();
          return channel;
        },
      );
      addTearDown(controller.dispose);

      expect(controller.isConnected, isFalse);
      expect(controller.isOfflineMode, isFalse);
      expect(
        controller.shareableInviteText,
        contains('https://lama.haeussler.name/?room=ABCD'),
      );
      expect(
        parseRoomCodeFromInput(controller.shareableInviteText!),
        'ABCD',
      );

      await controller.connect();

      expect(controller.isConnected, isTrue);
      expect(controller.isConnecting, isFalse);
      expect(connectedUri?.scheme, 'wss');
      expect(connectedUri?.path, '/api/room/ABCD/ws');
      expect(connectedUri?.queryParameters['variant'], 'crazy');

      // 1. JOIN_ROOM nach Verbindungsaufbau gesendet
      expect(channel.sentJsonMessages, hasLength(1));
      expect(channel.sentJsonMessages.first, <String, dynamic>{
        'type': 'JOIN_ROOM',
        'roomCode': 'ABCD',
        'playerName': 'Alex',
        'sessionId': 'sid-host',
      });

      // 2. STATE_UPDATE empfangen & geparst
      channel.emitServerJson(<String, dynamic>{
        'type': 'STATE_UPDATE',
        'state': _sampleRoomViewJson(),
      });
      await Future<void>.delayed(Duration.zero);

      final state = controller.roomState;
      expect(state, isNotNull);
      expect(state!.roomCode, 'ABCD');
      expect(state.variant, GameVariant.crazy);
      expect(state.phase, GamePhase.inRound);
      expect(state.topDiscardCard, CardValue.n3);
      expect(
        state.myPlayer.hand,
        <CardValue>[
          CardValue.n1,
          CardValue.n4,
          CardValue.plus4,
          CardValue.lama,
          CardValue.pinkLama,
          CardValue.goldenLama,
          CardValue.drawTwo,
        ],
      );
      expect(state.opponents.single.name, 'Mila');

      // 3. PLAY_CARD: Zahlenkarte muss als JSON-int (1..6), Sonderkarte als JSON-String gesendet werden!
      await controller.playCard(CardValue.n4);
      await controller.playCard(CardValue.plus4);
      await controller.playCard(CardValue.goldenLama);

      final playIntMsg = channel.sentJsonMessages[1];
      expect(playIntMsg['type'], 'PLAY_CARD');
      expect(playIntMsg['card'], isA<int>());
      expect(playIntMsg['card'], 4);

      final playPlusMsg = channel.sentJsonMessages[2];
      expect(playPlusMsg['type'], 'PLAY_CARD');
      expect(playPlusMsg['card'], isA<String>());
      expect(playPlusMsg['card'], '4+');

      final playGoldenMsg = channel.sentJsonMessages[3];
      expect(playGoldenMsg['type'], 'PLAY_CARD');
      expect(playGoldenMsg['card'], isA<String>());
      expect(playGoldenMsg['card'], 'GL');

      // 4. Weitere ClientMessage-Aktionen (EXCHANGE_CHIPS, DISCARD_CHIP, DRAW_CARD, FOLD, START_GAME, NEXT_ROUND, NEW_GAME)
      await controller.exchangeChips(from: ChipType.white);
      await controller.exchangeChips(from: ChipType.black);
      await controller.discardChip(ChipType.pink);
      await controller.drawCard();
      await controller.fold();
      await controller.startGame();
      await controller.nextRound();
      await controller.newGame();

      expect(channel.sentJsonMessages[4], <String, dynamic>{
        'type': 'EXCHANGE_CHIPS',
        'from': 'white',
      });
      expect(channel.sentJsonMessages[5], <String, dynamic>{
        'type': 'EXCHANGE_CHIPS',
        'from': 'black',
      });
      expect(channel.sentJsonMessages[6], <String, dynamic>{
        'type': 'DISCARD_CHIP',
        'chipType': 'pink',
      });
      expect(channel.sentJsonMessages[7], <String, dynamic>{
        'type': 'DRAW_CARD',
      });
      expect(channel.sentJsonMessages[8], <String, dynamic>{
        'type': 'FOLD',
      });
      expect(channel.sentJsonMessages[9], <String, dynamic>{
        'type': 'START_GAME',
      });
      expect(channel.sentJsonMessages[10], <String, dynamic>{
        'type': 'NEXT_ROUND',
      });
      expect(channel.sentJsonMessages[11], <String, dynamic>{
        'type': 'NEW_GAME',
      });

      // 5. ERROR & clearError()
      channel.emitServerJson(<String, dynamic>{
        'type': 'ERROR',
        'message': 'Du bist nicht an der Reihe.',
      });
      await Future<void>.delayed(Duration.zero);
      expect(controller.errorMessage, 'Du bist nicht an der Reihe.');

      controller.clearError();
      expect(controller.errorMessage, isNull);

      // 6. NOTIFICATION
      channel.emitServerJson(<String, dynamic>{
        'type': 'NOTIFICATION',
        'text': 'Alex hat einen pinken 20er-Chip abgegeben!',
        'tone': 'success',
      });
      await Future<void>.delayed(Duration.zero);
      expect(controller.latestNotification, isNotNull);
      expect(
        controller.latestNotification!.text,
        'Alex hat einen pinken 20er-Chip abgegeben!',
      );
      expect(controller.latestNotification!.tone, NotificationTone.success);

      // 7. LEAVE_ROOM stoppt Verbindung & Reconnect sauber
      await controller.leaveRoom();
      expect(channel.sentJsonMessages.last, <String, dynamic>{
        'type': 'LEAVE_ROOM',
      });
      expect(channel._sink.isClosed, isTrue);
      expect(controller.isConnected, isFalse);
      expect(controller.roomState, isNull);
      expect(controller.hasPendingReconnect, isFalse);
    });

    test('exponentieller Backoff (1s -> 30s) und App-Lifecycle Pause/Resume', () async {
      final channels = <_FakeWebSocketChannel>[];
      final controller = OnlineGameController(
        serverBaseUrl: 'http://localhost:8787',
        roomCode: 'LAMA',
        playerName: 'Alex',
        sessionId: 'sid-1',
        random: Random(42),
        channelFactory: (_) {
          final ch = _FakeWebSocketChannel();
          channels.add(ch);
          return ch;
        },
      );
      addTearDown(controller.dispose);

      // Backoff-Grenzen prüfen (1s, 2s, 4s, 8s, 16s, gedeckelt bei 30s + max 500ms Jitter)
      expect(
        controller.computeReconnectDelay(0).inMilliseconds,
        inInclusiveRange(1000, 1500),
      );
      expect(
        controller.computeReconnectDelay(1).inMilliseconds,
        inInclusiveRange(2000, 2500),
      );
      expect(
        controller.computeReconnectDelay(2).inMilliseconds,
        inInclusiveRange(4000, 4500),
      );
      expect(
        controller.computeReconnectDelay(4).inMilliseconds,
        inInclusiveRange(16000, 16500),
      );
      expect(
        controller.computeReconnectDelay(8).inMilliseconds,
        inInclusiveRange(30000, 30500),
      );

      await controller.connect();
      expect(channels, hasLength(1));
      expect(controller.isConnected, isTrue);

      // Unerwarteter Verbindungsabbruch -> plant Reconnect
      await channels.first.closeFromServer();
      await Future<void>.delayed(Duration.zero);

      expect(controller.isConnected, isFalse);
      expect(controller.reconnectAttempt, 1);
      expect(controller.hasPendingReconnect, isTrue);

      // App geht in den Hintergrund -> Reconnect-Timer wird pausiert
      controller.didChangeAppLifecycleState(AppLifecycleState.paused);
      expect(controller.hasPendingReconnect, isFalse);

      // App kehrt in den Vordergrund zurück -> verbindet sofort neu
      controller.didChangeAppLifecycleState(AppLifecycleState.resumed);
      await Future<void>.delayed(Duration.zero);

      expect(channels, hasLength(2));
      expect(controller.isConnected, isTrue);
      expect(controller.reconnectAttempt, 0);
      expect(channels[1].sentJsonMessages.single['type'], 'JOIN_ROOM');
    });
  });
}
