import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:lama_mobile/main.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/network/lama_network.dart';
import 'package:lama_mobile/screens/home_screen.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:lama_mobile/widgets/lama_card.dart';
import 'package:lama_mobile/widgets/player_hand_area.dart';
import 'package:lama_mobile/widgets/round_summary_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';

void _setViewportSize(WidgetTester tester, Size logicalSize) {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = logicalSize;
  addTearDown(() {
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues(<String, Object>{
      ServerConfigStore.playerNamePrefKey: 'Alex',
    });
  });

  group('HomeScreen responsive layout & controls', () {
    testWidgets(
      'renders cleanly at narrow 320x640 viewport across modes and sheets without overflow',
      (tester) async {
        _setViewportSize(tester, const Size(320, 640));
        final store = await ServerConfigStore.load();

        await tester.pumpWidget(LamaMobileApp(configStore: store));
        await tester.pumpAndSettle();

        expect(find.text('L.A.M.A.'), findsOneWidget);
        expect(find.text('v$kLamaAppVersion'), findsOneWidget);
        expect(find.text('Neues Spiel erstellen'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Open Server-Einstellungen bottom sheet at 320px width
        await tester.ensureVisible(
          find.byKey(const Key('server-settings-button')),
        );
        await tester.tap(find.byKey(const Key('server-settings-button')));
        await tester.pumpAndSettle();

        expect(find.text('Server-Einstellungen'), findsOneWidget);
        expect(find.text('http://10.0.2.2:8787'), findsOneWidget);
        expect(find.text('http://localhost:8787'), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.tap(find.byKey(const Key('server-preset-1')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('save-server-url-button')));
        await tester.pumpAndSettle();
        expect(store.serverBaseUrl, 'http://10.0.2.2:8787');

        // Switch to Offline KI-Bots tab at 320x640
        await tester.ensureVisible(
          find.byKey(const Key('mode-selector-offline')),
        );
        await tester.tap(find.byKey(const Key('mode-selector-offline')));
        await tester.pumpAndSettle();

        expect(find.text('Offline-Spiel starten'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'renders cleanly at 390x844 mobile and 1024x768 tablet viewports without overflow',
      (tester) async {
        _setViewportSize(tester, const Size(390, 844));
        final store = await ServerConfigStore.load();

        await tester.pumpWidget(LamaMobileApp(configStore: store));
        await tester.pumpAndSettle();
        expect(find.text('L.A.M.A.'), findsOneWidget);
        expect(tester.takeException(), isNull);

        // Switch to tablet landscape (two-column layout showing Online & Offline side-by-side)
        tester.view.physicalSize = const Size(1024, 768);
        await tester.pumpAndSettle();
        expect(find.text('Neues Spiel erstellen'), findsOneWidget);
        expect(find.text('Offline-Spiel starten'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('LamaCard 18 variants & compact xxs mode (AGENTS.md §6.21)', () {
    testWidgets(
      'renders all 18 CardValue variants in md and xxs compact sizes plus faceDown with zero overflow',
      (tester) async {
        _setViewportSize(tester, const Size(390, 844));

        await tester.pumpWidget(
          MaterialApp(
            theme: LamaTheme.darkTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        const LamaCard(
                          key: Key('face-down-md'),
                          faceDown: true,
                          size: LamaCardSize.md,
                        ),
                        for (final val in CardValue.values)
                          LamaCard(
                            key: Key('md-${val.name}'),
                            value: val,
                            size: LamaCardSize.md,
                            playable: true,
                            onPlay: (_) {},
                          ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 4,
                      runSpacing: 4,
                      children: [
                        const LamaCard(
                          key: Key('face-down-xxs'),
                          faceDown: true,
                          size: LamaCardSize.xxs,
                        ),
                        for (final val in CardValue.values)
                          LamaCard(
                            key: Key('xxs-${val.name}'),
                            value: val,
                            size: LamaCardSize.xxs,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(CardValue.values.length, 18);
        for (final val in CardValue.values) {
          expect(find.byKey(Key('md-${val.name}')), findsOneWidget);
          final xxsFinder = find.byKey(Key('xxs-${val.name}'));
          expect(xxsFinder, findsOneWidget);
          final xxsSize = tester.getSize(xxsFinder);
          expect(xxsSize.width, 28.0);
          expect(xxsSize.height, 40.0);
        }

        // Full md cards show sub-labels ('GOLD', 'PINK', 'SKIP', 'ZIEH 2', 'GIFT'),
        // while xxs compact cards hide them so only 1 of each sub-label exists!
        expect(find.text('GOLD'), findsOneWidget);
        expect(find.text('PINK'), findsOneWidget);
        expect(find.text('SKIP'), findsOneWidget);
        expect(find.text('ZIEH 2'), findsOneWidget);
        expect(find.text('GIFT'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('PlayerHandArea fixed 60dp controls bar & chip exchange (§6.23–§6.24)', () {
    testWidgets(
      'keeps fixed 60.0 height and keeps 10->1 and 2x10->20 buttons scrollable & clickable at 320px',
      (tester) async {
        _setViewportSize(tester, const Size(320, 640));
        ChipType? exchangedFrom;

        Widget buildHand({
          required bool isTurn,
          required ChipCount chips,
        }) {
          return MaterialApp(
            theme: LamaTheme.darkTheme,
            home: Scaffold(
              body: Center(
                child: PlayerHandArea(
                  hand: const [
                    CardValue.n1,
                    CardValue.plus3,
                    CardValue.goldenLama,
                    CardValue.skip,
                  ],
                  chips: chips,
                  totalScore: chips.totalPoints,
                  status: PlayerStatus.active,
                  isTurn: isTurn,
                  validPlays: const [CardValue.n1, CardValue.goldenLama],
                  canDraw: isTurn,
                  canFold: isTurn,
                  hasPinkChips: true,
                  onPlayCard: (_) {},
                  onDrawCard: () {},
                  onFold: () {},
                  onExchangeChips: (from) => exchangedFrom = from,
                ),
              ),
            ),
          );
        }

        // State 1: Waiting (minimal controls)
        await tester.pumpWidget(
          buildHand(isTurn: false, chips: const ChipCount()),
        );
        await tester.pumpAndSettle();
        final waitingHeight =
            tester.getSize(find.byKey(const Key('controls-bar'))).height;
        expect(waitingHeight, 60.0);

        // State 2: Active turn with maximum buttons (10->1, 2x10->20, Ziehen, Aussteigen) at 320px
        await tester.pumpWidget(
          buildHand(
            isTurn: true,
            chips: const ChipCount(white: 12, black: 3, pink: 1),
          ),
        );
        await tester.pumpAndSettle();
        final busyHeight =
            tester.getSize(find.byKey(const Key('controls-bar'))).height;
        expect(busyHeight, 60.0);
        expect(tester.takeException(), isNull);

        // Scroll left chip/exchange bar independently and tap both exchange buttons
        final whiteBtn = find.byKey(const Key('exchange-white-button'));
        await tester.ensureVisible(whiteBtn);
        await tester.pumpAndSettle();
        await tester.tap(whiteBtn);
        await tester.pump();
        expect(exchangedFrom, ChipType.white);

        final blackBtn = find.byKey(const Key('exchange-black-button'));
        await tester.ensureVisible(blackBtn);
        await tester.pumpAndSettle();
        await tester.tap(blackBtn);
        await tester.pump();
        expect(exchangedFrom, ChipType.black);
        expect(tester.takeException(), isNull);
      },
    );
  });

  group('RoundSummaryOverlay & Bonus Chip Return', () {
    testWidgets(
      'allows returning bonus chip and renders xxs special cards cleanly at 320px',
      (tester) async {
        _setViewportSize(tester, const Size(320, 640));
        ChipType? discardedChip;

        const roomView = ClientRoomView(
          roomCode: 'CRZY',
          hostId: 'me',
          variant: GameVariant.crazy,
          isHost: true,
          phase: GamePhase.inRound,
          roundNumber: 2,
          myPlayer: MyPlayerView(
            id: 'me',
            name: 'Alex',
            chips: ChipCount(white: 3, black: 1, pink: 1),
            totalScore: 33,
            hand: [],
            status: PlayerStatus.active,
            isTurn: false,
            validPlays: [],
            canDraw: false,
            canFold: false,
          ),
          opponents: [
            ClientOpponentView(
              id: 'bot_1',
              name: 'Alpaka Anna',
              chips: ChipCount(white: 5, black: 2, pink: 1),
              totalScore: 45,
              cardCount: 6,
              status: PlayerStatus.folded,
              connected: true,
              isTurn: false,
            ),
          ],
          discardPileCount: 12,
          drawPileCount: 30,
          isSoloEndspurt: false,
          pendingChipDiscardPlayerId: 'me',
          lastRoundSummary: [
            RoundPlayerScore(
              playerId: 'me',
              playerName: 'Alex',
              cards: [],
              uniquePoints: 0,
              chipsAdded: ChipCount(),
              totalScoreAfterRound: 33,
            ),
            RoundPlayerScore(
              playerId: 'bot_1',
              playerName: 'Alpaka Anna',
              cards: [
                CardValue.goldenLama,
                CardValue.pinkLama,
                CardValue.lama,
                CardValue.skip,
                CardValue.drawTwo,
                CardValue.gift,
              ],
              uniquePoints: 30,
              chipsAdded: ChipCount(black: 1, pink: 1),
              totalScoreAfterRound: 45,
            ),
          ],
        );

        await tester.pumpWidget(
          MediaQuery(
            data: const MediaQueryData(disableAnimations: true),
            child: MaterialApp(
              theme: LamaTheme.darkTheme,
              home: Scaffold(
                body: RoundSummaryOverlay(
                  state: roomView,
                  onDiscardChip: (c) => discardedChip = c,
                  onNextRound: () {},
                  onNewGame: () {},
                  onLeaveRoom: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('bonus-chip-return-box')), findsOneWidget);
        expect(find.byKey(const Key('discard-pink-chip')), findsOneWidget);
        expect(find.byKey(const Key('discard-black-chip')), findsOneWidget);
        expect(find.byKey(const Key('discard-white-chip')), findsOneWidget);
        expect(tester.takeException(), isNull);

        await tester.ensureVisible(find.byKey(const Key('discard-pink-chip')));
        await tester.tap(find.byKey(const Key('discard-pink-chip')));
        await tester.pump();
        expect(discardedChip, ChipType.pink);
      },
    );
  });

  group('End-to-end Offline KI-Bot match flow (Crazy variant)', () {
    testWidgets(
      'selects Crazy variant, enters Lobby, starts game with 6 cards, opens Rules & Version modals, plays a turn action, and exits cleanly',
      (tester) async {
        _setViewportSize(tester, const Size(390, 844));
        final store = await ServerConfigStore.load();

        await tester.pumpWidget(
          LamaMobileApp(
            configStore: store,
            initialMode: PlayMode.offlineBots,
          ),
        );
        await tester.pumpAndSettle();

        // 1. Select Crazy variant
        await tester.tap(find.byKey(const Key('variant-option-crazy')));
        await tester.pumpAndSettle();
        expect(
          find.textContaining('goldenes Lama'),
          findsOneWidget,
        );

        // 2. Start Offline KI-Bot game -> enters Lobby
        await tester.ensureVisible(
          find.byKey(const Key('start-offline-game-button')),
        );
        await tester.tap(find.byKey(const Key('start-offline-game-button')));
        await tester.pumpAndSettle();

        expect(find.text('LAMA Spiellobby'), findsOneWidget);
        expect(find.byKey(const Key('header-offline-badge')), findsOneWidget);
        expect(find.byKey(const Key('variant-badge')), findsOneWidget);
        expect(find.text('Alpaka Anna'), findsOneWidget);
        expect(find.text('Lama Leo'), findsOneWidget);

        // 3. Tap "Spiel starten" -> deals 6 hand cards in Round 1
        await tester.ensureVisible(
          find.byKey(const Key('lobby-start-game-button')),
        );
        await tester.tap(find.byKey(const Key('lobby-start-game-button')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 250));

        expect(find.text('Durchgang 1'), findsOneWidget);
        final handCards = find.descendant(
          of: find.byKey(const Key('player-hand')),
          matching: find.byType(LamaCard),
        );
        expect(handCards, findsNWidgets(6));
        expect(tester.takeException(), isNull);

        // 4. Open RulesModal & verify Crazy Edition German rules, then close
        await tester.tap(find.byKey(const Key('rules-button')));
        await tester.pumpAndSettle();
        expect(find.text('LAMA Spielregeln'), findsOneWidget);
        expect(
          find.textContaining('Crazy Edition Highlights'),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('close-rules-button')));
        await tester.pumpAndSettle();

        // 5. Open VersionInfoModal & verify v2.5.0, then close
        await tester.tap(find.byKey(const Key('version-info-button')));
        await tester.pumpAndSettle();
        expect(find.text('v$kLamaAppVersion'), findsOneWidget);
        await tester.tap(find.text('Schließen'));
        await tester.pumpAndSettle();

        // 6. Execute a valid turn action (play first playable card, else draw)
        final playableCardFinder = find.byWidgetPredicate(
          (w) => w is LamaCard && !w.faceDown && w.playable && !w.disabled,
        );
        if (playableCardFinder.evaluate().isNotEmpty) {
          await tester.ensureVisible(playableCardFinder.first);
          await tester.tap(playableCardFinder.first);
        } else {
          await tester.tap(find.byKey(const Key('draw-button')));
        }
        // Pump enough time for human notification timer (4s) and any scheduled bot turns
        await tester.pump(const Duration(seconds: 5));
        expect(tester.takeException(), isNull);

        // 7. Leave room cleanly so all controller/banner timers are cancelled
        await tester.tap(find.byKey(const Key('leave-room-button')));
        await tester.pumpAndSettle();
        final confirmLeave = find.byKey(const Key('confirm-leave-button'));
        if (confirmLeave.evaluate().isNotEmpty) {
          await tester.tap(confirmLeave);
          await tester.pumpAndSettle();
        }

        expect(find.text('L.A.M.A.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  });
}
