import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:lama_mobile/widgets/chip_display.dart';
import 'package:lama_mobile/widgets/lama_card.dart';

/// Displays all opponents along the top of the game table with turn highlight rings,
/// mini card backs, folded/disconnected badges, and chip counts.
class OpponentStrip extends StatelessWidget {
  const OpponentStrip({
    super.key,
    required this.opponents,
  });

  final List<ClientOpponentView> opponents;

  @override
  Widget build(BuildContext context) {
    if (opponents.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final screenHeight = MediaQuery.sizeOf(context).height;
        final isCompact = constraints.maxWidth < 600 || screenHeight < 700;

        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          clipBehavior: Clip.none,
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minWidth: (constraints.maxWidth - 8).clamp(0.0, double.infinity),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                for (int i = 0; i < opponents.length; i++) ...[
                  if (i > 0) SizedBox(width: isCompact ? 8 : 14),
                  OpponentTile(
                    opponent: opponents[i],
                    compact: isCompact,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class OpponentTile extends StatelessWidget {
  const OpponentTile({
    super.key,
    required this.opponent,
    this.compact = false,
  });

  final ClientOpponentView opponent;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final isFolded = opponent.status == PlayerStatus.folded;
    final isDisconnected =
        !opponent.connected || opponent.status == PlayerStatus.disconnected;
    final maxFanCards = compact ? 4 : 7;
    final visibleFanCount = math.min(opponent.cardCount, maxFanCards);

    final borderColor = opponent.isTurn
        ? LamaColors.amber400
        : isFolded
            ? LamaColors.slate700.withAlpha(140)
            : LamaColors.slate800;

    final bgColor = opponent.isTurn
        ? LamaColors.amber500.withAlpha(38)
        : isFolded
            ? LamaColors.slate900.withAlpha(115)
            : LamaColors.slate900.withAlpha(185);

    final initial = opponent.name.trim().isNotEmpty
        ? opponent.name.trim().substring(0, 1).toUpperCase()
        : '?';

    return Opacity(
      opacity: isFolded && !opponent.isTurn ? 0.76 : 1.0,
      child: Container(
        constraints: BoxConstraints(
          minWidth: compact ? 118 : 148,
          maxWidth: compact ? 168 : 210,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: compact ? 8 : 12,
          vertical: compact ? 7 : 10,
        ),
        decoration: BoxDecoration(
          color: bgColor,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: borderColor,
            width: opponent.isTurn ? 2.0 : 1.2,
          ),
          boxShadow: [
            if (opponent.isTurn)
              BoxShadow(
                color: LamaColors.amber400.withAlpha(90),
                blurRadius: 14,
                spreadRadius: 1,
              ),
            BoxShadow(
              color: Colors.black.withAlpha(70),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // Header: Avatar + Name + Status pill
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: compact ? 22 : 28,
                  height: compact ? 22 : 28,
                  alignment: Alignment.center,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      colors: [LamaColors.emerald600, LamaColors.teal400],
                    ),
                  ),
                  child: Text(
                    initial,
                    style: TextStyle(
                      color: LamaColors.slate950,
                      fontWeight: FontWeight.w900,
                      fontSize: compact ? 11 : 13,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    opponent.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: LamaColors.slate100,
                      fontWeight: FontWeight.w800,
                      fontSize: compact ? 12 : 13.5,
                    ),
                  ),
                ),
                if (isDisconnected) ...[
                  const SizedBox(width: 4),
                  const Tooltip(
                    message: 'Getrennt',
                    child: Icon(
                      Icons.wifi_off_rounded,
                      size: 14,
                      color: LamaColors.rose400,
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 5),

            // Status / Turn badge + Card count + mini card backs
            Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                if (opponent.isTurn)
                  const _StatusBadge(
                    label: 'Am Zug',
                    background: LamaColors.amber500,
                    foreground: LamaColors.slate950,
                  )
                else if (isFolded)
                  const _StatusBadge(
                    label: 'Ausgestiegen',
                    background: LamaColors.slate700,
                    foreground: LamaColors.slate200,
                  )
                else if (isDisconnected)
                  const _StatusBadge(
                    label: 'Getrennt',
                    background: LamaColors.rose950,
                    foreground: LamaColors.rose300,
                  ),
                if (opponent.isTurn || isFolded || isDisconnected)
                  const SizedBox(width: 6),
                if (visibleFanCount > 0)
                  SizedBox(
                    width: (compact ? 18.0 : 24.0) +
                        (visibleFanCount - 1) * (compact ? 8.0 : 11.0),
                    height: compact ? 28 : 42,
                    child: Stack(
                      alignment: Alignment.centerLeft,
                      children: [
                        for (int idx = 0; idx < visibleFanCount; idx++)
                          Positioned(
                            left: idx * (compact ? 8.0 : 11.0),
                            child: Transform.rotate(
                              angle: (idx - (visibleFanCount - 1) / 2) * 0.07,
                              child: SizedBox(
                                width: compact ? 18 : 24,
                                height: compact ? 26 : 36,
                                child: FittedBox(
                                  fit: BoxFit.contain,
                                  child: LamaCard(
                                    faceDown: true,
                                    size: compact
                                        ? LamaCardSize.xxs
                                        : LamaCardSize.sm,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                const SizedBox(width: 5),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: LamaColors.slate950.withAlpha(170),
                    borderRadius: BorderRadius.circular(999),
                    border: Border.all(color: LamaColors.slate700),
                  ),
                  child: Text(
                    '${opponent.cardCount} ${opponent.cardCount == 1 ? 'Karte' : 'Karten'}',
                    style: TextStyle(
                      color: LamaColors.slate300,
                      fontWeight: FontWeight.w800,
                      fontSize: compact ? 10 : 11,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 5),

            // Chips display (scaled down gracefully if ultra-tight)
            FittedBox(
              fit: BoxFit.scaleDown,
              child: ChipDisplay(
                chips: opponent.chips,
                totalScore: opponent.totalScore,
                size: LamaChipSize.sm,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.label,
    required this.background,
    required this.foreground,
  });

  final String label;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: foreground,
          fontWeight: FontWeight.w900,
          fontSize: 9.5,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}
