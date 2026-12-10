import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:lama_mobile/widgets/confetti_overlay.dart';
import 'package:lama_mobile/widgets/lama_card.dart';

/// Modal overlay displayed during bonus chip discard (`pendingChipDiscardPlayerId != null`),
/// `ROUND_SUMMARY`, and `GAME_OVER` phases.
class RoundSummaryOverlay extends StatelessWidget {
  const RoundSummaryOverlay({
    super.key,
    required this.state,
    required this.onDiscardChip,
    required this.onNextRound,
    required this.onNewGame,
    required this.onLeaveRoom,
  });

  final ClientRoomView state;
  final ValueChanged<ChipType> onDiscardChip;
  final VoidCallback onNextRound;
  final VoidCallback onNewGame;
  final VoidCallback onLeaveRoom;

  bool get _shouldShow =>
      state.phase == GamePhase.roundSummary ||
      state.phase == GamePhase.gameOver ||
      state.pendingChipDiscardPlayerId != null;

  @override
  Widget build(BuildContext context) {
    if (!_shouldShow) {
      return const SizedBox.shrink();
    }

    final isGameOver = state.phase == GamePhase.gameOver;
    final pendingId = state.pendingChipDiscardPlayerId;
    final isPendingMyChipDiscard = pendingId == state.myPlayer.id;
    final summaryRows = state.lastRoundSummary ?? const <RoundPlayerScore>[];
    final mySummary = summaryRows
        .where((row) => row.playerId == state.myPlayer.id)
        .firstOrNull;
    final hasZeroPointFinish = mySummary != null && mySummary.cards.isEmpty;
    final showConfetti =
        isGameOver || isPendingMyChipDiscard || hasZeroPointFinish;

    String? pendingOpponentName;
    if (pendingId != null && !isPendingMyChipDiscard) {
      pendingOpponentName = state.opponents
          .where((opp) => opp.id == pendingId)
          .map((opp) => opp.name)
          .firstOrNull;
    }

    return Semantics(
      scopesRoute: true,
      namesRoute: true,
      label: isGameOver
          ? 'Spiel beendet'
          : 'Durchgang ${state.roundNumber} Abrechnung',
      child: Stack(
        children: [
          // Scrim backdrop
          Positioned.fill(
            child: ColoredBox(
              color: LamaColors.slate950.withAlpha(220),
            ),
          ),

          // Scrollable summary dialog card
          Positioned.fill(
            child: SafeArea(
              child: Center(
                child: SingleChildScrollView(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 640),
                    child: Container(
                      key: const Key('round-summary-dialog'),
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        color: LamaColors.slate900,
                        borderRadius: BorderRadius.circular(26),
                        border: Border.all(
                          color: isGameOver
                              ? LamaColors.amber400.withAlpha(160)
                              : LamaColors.slate700,
                          width: isGameOver ? 1.8 : 1.2,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withAlpha(150),
                            blurRadius: 28,
                            offset: const Offset(0, 12),
                          ),
                        ],
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          _buildHeader(isGameOver),
                          const SizedBox(height: 16),

                          // Bonus Chip Return Picker (`pendingChipDiscardPlayerId == myPlayer.id`)
                          if (isPendingMyChipDiscard) ...[
                            _buildBonusChipPicker(),
                            const SizedBox(height: 16),
                          ] else if (pendingId != null) ...[
                            Container(
                              padding: const EdgeInsets.all(12),
                              margin: const EdgeInsets.only(bottom: 16),
                              decoration: BoxDecoration(
                                color: LamaColors.amber500.withAlpha(32),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: LamaColors.amber400.withAlpha(120),
                                ),
                              ),
                              child: Text(
                                '⏳ ${pendingOpponentName ?? 'Mitspieler'} wählt gerade einen Bonus-Chip zur Rückgabe...',
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: LamaColors.amber300,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                ),
                              ),
                            ),
                          ],

                          // Per-player scores with `LamaCardSize.xxs` remaining cards
                          for (int i = 0; i < summaryRows.length; i++) ...[
                            if (i > 0) const SizedBox(height: 10),
                            _PlayerScoreRow(
                              score: summaryRows[i],
                              isMe: summaryRows[i].playerId ==
                                  state.myPlayer.id,
                              isWinner: isGameOver &&
                                  (state.winners?.any(
                                        (w) =>
                                            w.id == summaryRows[i].playerId,
                                      ) ??
                                      false),
                            ),
                          ],

                          if (pendingId == null) ...[
                            const SizedBox(height: 20),
                            _buildFooterActions(isGameOver),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),

          // CustomPainter confetti burst overlay (`IgnorePointer`)
          Positioned.fill(
            child: ConfettiOverlay(active: showConfetti),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(bool isGameOver) {
    final winners = state.winners ?? const <WinnerInfo>[];

    if (isGameOver) {
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 60,
            height: 60,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: LamaColors.amber500.withAlpha(45),
              border: Border.all(color: LamaColors.amber400, width: 2),
            ),
            child: const Icon(
              Icons.emoji_events_rounded,
              color: LamaColors.amber400,
              size: 34,
            ),
          ),
          const SizedBox(height: 10),
          const Text(
            'Spiel beendet!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: LamaColors.amber400,
              fontWeight: FontWeight.w900,
              fontSize: 24,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Mindestens ein Spieler hat 40 Minuspunkte erreicht.',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: LamaColors.slate300,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (winners.isNotEmpty) ...[
            const SizedBox(height: 12),
            Container(
              key: const Key('winner-podium-banner'),
              padding:
                  const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: LamaColors.emerald500.withAlpha(45),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(
                  color: LamaColors.emerald400.withAlpha(140),
                ),
              ),
              child: Text(
                '🏆 Sieger: ${winners.map((w) => '${w.name} (${w.score} Pkt.)').join(', ')}',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: LamaColors.emerald300,
                  fontWeight: FontWeight.w900,
                  fontSize: 14,
                ),
              ),
            ),
          ],
        ],
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Wrap(
          alignment: WrapAlignment.center,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 6,
          children: [
            Text(
              'Durchgang ${state.roundNumber} beendet',
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: LamaColors.slate100,
                fontWeight: FontWeight.w900,
                fontSize: 22,
              ),
            ),
            const Icon(
              Icons.auto_awesome_rounded,
              color: LamaColors.amber400,
              size: 22,
            ),
          ],
        ),
        const SizedBox(height: 3),
        const Text(
          'Abrechnung nach dem Einmaligkeits-Prinzip',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: LamaColors.slate400,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
    );
  }

  Widget _buildBonusChipPicker() {
    final myChips = state.myPlayer.chips;
    return Container(
      key: const Key('bonus-chip-return-box'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: LamaColors.amber500.withAlpha(38),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: LamaColors.amber400, width: 1.8),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text(
            '🎉 Du hast alle Karten abgelegt!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: LamaColors.amber300,
              fontWeight: FontWeight.w900,
              fontSize: 16,
            ),
          ),
          const SizedBox(height: 4),
          const Text(
            'Als Belohnung darfst du einen deiner Chips abgeben:',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: LamaColors.slate200,
              fontWeight: FontWeight.w600,
              fontSize: 12.5,
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 10,
            runSpacing: 10,
            children: [
              if (myChips.pink > 0)
                _BonusChipButton(
                  key: const Key('discard-pink-chip'),
                  tokenText: '20',
                  label: 'Pinken 20er abgeben (-20 Pkt.)',
                  background: LamaColors.pink500,
                  foreground: LamaColors.pink950,
                  tokenBg: LamaColors.pink300,
                  onTap: () {
                    HapticFeedback.heavyImpact();
                    onDiscardChip(ChipType.pink);
                  },
                ),
              if (myChips.black > 0)
                _BonusChipButton(
                  key: const Key('discard-black-chip'),
                  tokenText: '10',
                  label: 'Schwarzen 10er abgeben (-10 Pkt.)',
                  background: LamaColors.slate950,
                  foreground: LamaColors.amber300,
                  borderColor: LamaColors.amber400,
                  tokenBg: LamaColors.slate800,
                  onTap: () {
                    HapticFeedback.heavyImpact();
                    onDiscardChip(ChipType.black);
                  },
                ),
              if (myChips.white > 0)
                _BonusChipButton(
                  key: const Key('discard-white-chip'),
                  tokenText: '1',
                  label: 'Weißen 1er abgeben (-1 Pkt.)',
                  background: LamaColors.slate100,
                  foreground: LamaColors.slate950,
                  tokenBg: LamaColors.slate300,
                  onTap: () {
                    HapticFeedback.heavyImpact();
                    onDiscardChip(ChipType.white);
                  },
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildFooterActions(bool isGameOver) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!isGameOver) ...[
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              key: const Key('next-round-button'),
              onPressed: () {
                HapticFeedback.mediumImpact();
                onNextRound();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: LamaColors.emerald500,
                foregroundColor: LamaColors.slate950,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                ),
              ),
              icon: const Icon(Icons.arrow_forward_rounded, size: 20),
              label: const Text(
                'Nächste Runde',
                style: TextStyle(
                  fontWeight: FontWeight.w900,
                  fontSize: 15,
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
        ],
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 10,
          runSpacing: 10,
          children: [
            ElevatedButton.icon(
              key: const Key('new-game-button'),
              onPressed: () {
                HapticFeedback.mediumImpact();
                onNewGame();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    isGameOver ? LamaColors.emerald500 : LamaColors.slate100,
                foregroundColor: LamaColors.slate950,
                minimumSize: const Size(140, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.replay_rounded, size: 18),
              label: const Text(
                'Neues Spiel',
                style: TextStyle(fontWeight: FontWeight.w900),
              ),
            ),
            OutlinedButton.icon(
              key: const Key('summary-leave-button'),
              onPressed: onLeaveRoom,
              style: OutlinedButton.styleFrom(
                backgroundColor: LamaColors.rose950.withAlpha(140),
                foregroundColor: LamaColors.rose300,
                side: BorderSide(color: LamaColors.rose500.withAlpha(110)),
                minimumSize: const Size(140, 46),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                ),
              ),
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text(
                'Raum verlassen',
                style: TextStyle(fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _BonusChipButton extends StatelessWidget {
  const _BonusChipButton({
    super.key,
    required this.tokenText,
    required this.label,
    required this.background,
    required this.foreground,
    required this.tokenBg,
    required this.onTap,
    this.borderColor,
  });

  final String tokenText;
  final String label;
  final Color background;
  final Color foreground;
  final Color tokenBg;
  final Color? borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: background,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: borderColor != null
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: borderColor!, width: 1.8),
                )
              : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 22,
                height: 22,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: tokenBg,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  tokenText,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 10.5,
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  label,
                  style: TextStyle(
                    color: foreground,
                    fontWeight: FontWeight.w900,
                    fontSize: 12.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlayerScoreRow extends StatelessWidget {
  const _PlayerScoreRow({
    required this.score,
    required this.isMe,
    required this.isWinner,
  });

  final RoundPlayerScore score;
  final bool isMe;
  final bool isWinner;

  String _chipsAddedSummary(ChipCount added) {
    final parts = <String>[];
    if (added.pink > 0) parts.add('${added.pink}×20');
    if (added.black > 0) parts.add('${added.black}×10');
    if (added.white > 0) parts.add('${added.white}×1');
    if (parts.isEmpty) return '0 Chips';
    return '+${parts.join(', ')}';
  }

  @override
  Widget build(BuildContext context) {
    final bonusPoints = switch (score.bonusChipReturned) {
      ChipType.pink => 20,
      ChipType.black => 10,
      ChipType.white => 1,
      null => null,
    };

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: isMe
            ? LamaColors.emerald950.withAlpha(95)
            : LamaColors.slate800.withAlpha(150),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isWinner
              ? LamaColors.amber400
              : isMe
                  ? LamaColors.emerald500.withAlpha(130)
                  : LamaColors.slate700,
          width: isWinner ? 1.8 : 1.0,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 4,
                children: [
                  if (isWinner)
                    const Text('🏆', style: TextStyle(fontSize: 15)),
                  Text(
                    score.playerName,
                    style: const TextStyle(
                      color: LamaColors.slate100,
                      fontWeight: FontWeight.w800,
                      fontSize: 14.5,
                    ),
                  ),
                  if (isMe)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: LamaColors.emerald500.withAlpha(55),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Text(
                        'DU',
                        style: TextStyle(
                          color: LamaColors.emerald300,
                          fontWeight: FontWeight.w900,
                          fontSize: 10,
                        ),
                      ),
                    ),
                  if (bonusPoints != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 1.5,
                      ),
                      decoration: BoxDecoration(
                        color: LamaColors.amber500.withAlpha(55),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        '-$bonusPoints CHIP-BONUS!',
                        style: const TextStyle(
                          color: LamaColors.amber300,
                          fontWeight: FontWeight.w900,
                          fontSize: 10,
                        ),
                      ),
                    ),
                ],
              ),
              Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 10,
                children: [
                  Text(
                    '+${score.uniquePoints} Pkt. (${_chipsAddedSummary(score.chipsAdded)})',
                    style: const TextStyle(
                      color: LamaColors.slate400,
                      fontWeight: FontWeight.w700,
                      fontSize: 12,
                    ),
                  ),
                  Text(
                    'Gesamt: ${score.totalScoreAfterRound} Pkt.',
                    style: const TextStyle(
                      color: LamaColors.rose300,
                      fontWeight: FontWeight.w900,
                      fontSize: 13.5,
                    ),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          if (score.cards.isEmpty)
            const Text(
              '0 Karten übrig (0 Minuspunkte)',
              style: TextStyle(
                color: LamaColors.emerald400,
                fontWeight: FontWeight.w800,
                fontSize: 12,
              ),
            )
          else
            Wrap(
              spacing: 4,
              runSpacing: 4,
              children: [
                for (int i = 0; i < score.cards.length; i++)
                  LamaCard(
                    value: score.cards[i],
                    size: LamaCardSize.xxs,
                  ),
              ],
            ),
        ],
      ),
    );
  }
}
