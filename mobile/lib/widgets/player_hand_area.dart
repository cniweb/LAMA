import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:lama_mobile/widgets/chip_display.dart';
import 'package:lama_mobile/widgets/lama_card.dart';

/// Renders the fixed-height 60.0dp player controls bar (`AGENTS.md` §6.23 & §6.24)
/// and the player's interactive sorted hand of [LamaCard] widgets.
class PlayerHandArea extends StatelessWidget {
  const PlayerHandArea({
    super.key,
    required this.hand,
    required this.chips,
    required this.totalScore,
    required this.status,
    required this.isTurn,
    required this.validPlays,
    required this.canDraw,
    required this.canFold,
    required this.hasPinkChips,
    required this.onPlayCard,
    required this.onDrawCard,
    required this.onFold,
    required this.onExchangeChips,
  });

  final List<CardValue> hand;
  final ChipCount chips;
  final int totalScore;
  final PlayerStatus status;
  final bool isTurn;
  final List<CardValue> validPlays;
  final bool canDraw;
  final bool canFold;
  final bool hasPinkChips;
  final ValueChanged<CardValue> onPlayCard;
  final VoidCallback onDrawCard;
  final VoidCallback onFold;
  final ValueChanged<ChipType> onExchangeChips;

  static int _cardSortOrder(CardValue card) {
    return switch (card) {
      CardValue.n1 => 10,
      CardValue.plus1 => 15,
      CardValue.n2 => 20,
      CardValue.plus2 => 25,
      CardValue.n3 => 30,
      CardValue.plus3 => 35,
      CardValue.n4 => 40,
      CardValue.plus4 => 45,
      CardValue.n5 => 50,
      CardValue.plus5 => 55,
      CardValue.n6 => 60,
      CardValue.plus6 => 65,
      CardValue.lama => 70,
      CardValue.pinkLama => 80,
      CardValue.goldenLama => 90,
      CardValue.skip => 100,
      CardValue.drawTwo => 110,
      CardValue.gift => 120,
    };
  }

  @override
  Widget build(BuildContext context) {
    final isFolded = status == PlayerStatus.folded;
    final sortedHand = List<CardValue>.of(hand)
      ..sort((a, b) => _cardSortOrder(a).compareTo(_cardSortOrder(b)));

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenHeight = MediaQuery.sizeOf(context).height;
        final isWide = constraints.maxWidth >= 640;
        final isCompactScreen =
            constraints.maxWidth < 380 || screenHeight < 680;
        final handCardSize = isWide
            ? LamaCardSize.md
            : isCompactScreen
                ? LamaCardSize.xs
                : LamaCardSize.xs;

        return Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 880),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Fixed-height 60.0 controls bar (`AGENTS.md` §6.23 & §6.24):
                // Left chip + exchange block scrolls horizontally independently of
                // the non-shrinking right action block so `10→1` and `2×10→20` are
                // ALWAYS clickable on 320px+ phones and the height never jumps!
                Container(
                  key: const Key('controls-bar'),
                  height: 60.0,
                  width: double.infinity,
                  padding: EdgeInsets.symmetric(
                    horizontal: constraints.maxWidth < 360 ? 8 : 12,
                  ),
                  decoration: BoxDecoration(
                    color: LamaColors.slate900.withAlpha(215),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(
                      color: isTurn
                          ? LamaColors.amber400.withAlpha(170)
                          : LamaColors.slate800,
                      width: isTurn ? 1.5 : 1.0,
                    ),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      // Left independently-scrollable chip & exchange block (§6.24)
                      Expanded(
                        child: SingleChildScrollView(
                          key: const Key('controls-chip-scroll'),
                          scrollDirection: Axis.horizontal,
                          physics: const ClampingScrollPhysics(),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              if (isWide) ...[
                                const Text(
                                  'Deine Chips:',
                                  style: TextStyle(
                                    color: LamaColors.slate300,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                                const SizedBox(width: 8),
                              ],
                              ChipDisplay(
                                chips: chips,
                                totalScore: totalScore,
                                size: LamaChipSize.sm,
                              ),
                              if (chips.white >= 10) ...[
                                const SizedBox(width: 8),
                                _ControlActionButton(
                                  key: const Key('exchange-white-button'),
                                  label: '10→1',
                                  tooltip:
                                      '10 weiße Chips gegen 1 schwarzen Chip tauschen',
                                  background: LamaColors.slate800,
                                  foreground: LamaColors.amber300,
                                  borderColor:
                                      LamaColors.amber400.withAlpha(120),
                                  onTap: () {
                                    HapticFeedback.mediumImpact();
                                    onExchangeChips(ChipType.white);
                                  },
                                ),
                              ],
                              if (hasPinkChips && chips.black >= 2) ...[
                                const SizedBox(width: 8),
                                _ControlActionButton(
                                  key: const Key('exchange-black-button'),
                                  label: '2×10→20',
                                  tooltip:
                                      '2 schwarze Chips gegen 1 pinken 20er-Chip tauschen',
                                  background:
                                      LamaColors.pink950.withAlpha(190),
                                  foreground: LamaColors.pink300,
                                  borderColor:
                                      LamaColors.pink400.withAlpha(130),
                                  onTap: () {
                                    HapticFeedback.mediumImpact();
                                    onExchangeChips(ChipType.black);
                                  },
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),

                      // Right non-shrinking turn actions / status block
                      _buildRightControls(constraints.maxWidth, isFolded),
                    ],
                  ),
                ),

                SizedBox(height: isCompactScreen ? 6 : 10),

                // Turn prompt pill on narrow phones where the inline badge is compact
                if (isTurn && constraints.maxWidth < 520)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: Container(
                      key: const Key('turn-indicator-pill'),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 2.5,
                      ),
                      decoration: BoxDecoration(
                        color: LamaColors.amber500,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: const Text(
                        'DU BIST AM ZUG!',
                        style: TextStyle(
                          color: LamaColors.slate950,
                          fontWeight: FontWeight.w900,
                          fontSize: 10.5,
                          letterSpacing: 0.6,
                        ),
                      ),
                    ),
                  ),

                // Hand Cards Area
                ConstrainedBox(
                  constraints: BoxConstraints(
                    minHeight: isWide ? 112 : 82,
                  ),
                  child: Center(
                    child: isFolded
                        ? Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 10,
                            ),
                            decoration: BoxDecoration(
                              color: LamaColors.slate900.withAlpha(130),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: LamaColors.slate700.withAlpha(160),
                              ),
                            ),
                            child: const Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  'Deine Karten liegen verdeckt vor dir.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: LamaColors.slate300,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12.5,
                                  ),
                                ),
                                SizedBox(height: 2),
                                Text(
                                  'Sie werden bei der Rundenabrechnung gewertet.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: LamaColors.slate400,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            ),
                          )
                        : sortedHand.isEmpty
                            ? const Text(
                                'Keine Karten mehr – Runde beendet!',
                                style: TextStyle(
                                  color: LamaColors.emerald400,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                ),
                              )
                            : SingleChildScrollView(
                                key: const Key('player-hand'),
                                scrollDirection: Axis.horizontal,
                                clipBehavior: Clip.none,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 6,
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    for (int i = 0;
                                        i < sortedHand.length;
                                        i++) ...[
                                      if (i > 0)
                                        SizedBox(
                                          width: isWide ? 10 : 6,
                                        ),
                                      LamaCard(
                                        key: Key(
                                          'hand-card-$i-${sortedHand[i].name}',
                                        ),
                                        value: sortedHand[i],
                                        size: handCardSize,
                                        playable: isTurn &&
                                            validPlays.contains(sortedHand[i]),
                                        disabled: isTurn &&
                                            !validPlays.contains(sortedHand[i]),
                                        onPlay: onPlayCard,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildRightControls(double maxWidth, bool isFolded) {
    final compactLabels = maxWidth < 380;

    if (isTurn) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (maxWidth >= 520) ...[
            Container(
              key: const Key('turn-indicator'),
              height: 36,
              padding: const EdgeInsets.symmetric(horizontal: 10),
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: LamaColors.amber500,
                borderRadius: BorderRadius.circular(999),
              ),
              child: const Text(
                'DU BIST AM ZUG!',
                style: TextStyle(
                  color: LamaColors.slate950,
                  fontWeight: FontWeight.w900,
                  fontSize: 11,
                  letterSpacing: 0.5,
                ),
              ),
            ),
            const SizedBox(width: 8),
          ],
          if (canDraw) ...[
            _ControlActionButton(
              key: const Key('draw-button'),
              label: compactLabels ? 'Ziehen' : 'Nachziehen',
              icon: Icons.add_circle_outline_rounded,
              tooltip: '1 Karte vom Nachziehstapel ziehen',
              background: LamaColors.blue600,
              foreground: LamaColors.blue100,
              onTap: () {
                HapticFeedback.selectionClick();
                onDrawCard();
              },
            ),
            if (canFold) const SizedBox(width: 6),
          ],
          if (canFold)
            _ControlActionButton(
              key: const Key('fold-button'),
              label: 'Aussteigen',
              icon: compactLabels ? null : Icons.logout_rounded,
              tooltip: 'Aus dem Durchgang aussteigen',
              background: LamaColors.rose600,
              foreground: Colors.white,
              onTap: () {
                HapticFeedback.mediumImpact();
                onFold();
              },
            ),
        ],
      );
    }

    if (isFolded) {
      return Container(
        height: 36,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: LamaColors.slate800,
          borderRadius: BorderRadius.circular(999),
        ),
        child: Text(
          compactLabels ? 'AUSGESTIEGEN' : 'DU BIST AUSGESTIEGEN',
          style: const TextStyle(
            color: LamaColors.slate400,
            fontWeight: FontWeight.w800,
            fontSize: 10.5,
            letterSpacing: 0.4,
          ),
        ),
      );
    }

    return SizedBox(
      height: 44,
      child: Center(
        child: Text(
          compactLabels ? 'Warten...' : 'Warten auf Mitspieler...',
          style: const TextStyle(
            color: LamaColors.slate400,
            fontWeight: FontWeight.w700,
            fontSize: 11.5,
          ),
        ),
      ),
    );
  }
}

class _ControlActionButton extends StatelessWidget {
  const _ControlActionButton({
    super.key,
    required this.label,
    required this.background,
    required this.foreground,
    required this.onTap,
    this.tooltip,
    this.icon,
    this.borderColor,
  });

  final String label;
  final String? tooltip;
  final IconData? icon;
  final Color background;
  final Color foreground;
  final Color? borderColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    Widget button = Material(
      color: background,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 44.0,
          padding: const EdgeInsets.symmetric(horizontal: 9),
          alignment: Alignment.center,
          decoration: borderColor != null
              ? BoxDecoration(
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: borderColor!),
                )
              : null,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 15, color: foreground),
                const SizedBox(width: 4),
              ],
              Text(
                label,
                style: TextStyle(
                  color: foreground,
                  fontWeight: FontWeight.w800,
                  fontSize: 11.5,
                  height: 1.0,
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (tooltip != null) {
      button = Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}
