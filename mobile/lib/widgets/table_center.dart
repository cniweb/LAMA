import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';
import 'package:lama_mobile/widgets/lama_card.dart';

/// Central felt table area displaying the Draw Pile (`Nachziehstapel`),
/// Top Discard (`Ablagestapel`), and Solo-Endspurt banner + discarded values indicator.
class TableCenter extends StatelessWidget {
  const TableCenter({
    super.key,
    required this.topDiscardCard,
    required this.discardPileCount,
    required this.drawPileCount,
    required this.isMyTurn,
    required this.canDraw,
    required this.isSoloEndspurt,
    required this.soloDiscardedValues,
    required this.onDrawCard,
  });

  final CardValue? topDiscardCard;
  final int discardPileCount;
  final int drawPileCount;
  final bool isMyTurn;
  final bool canDraw;
  final bool isSoloEndspurt;
  final List<CardValue>? soloDiscardedValues;
  final VoidCallback onDrawCard;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isTablet =
            constraints.maxWidth >= 700 && constraints.maxHeight >= 220;
        final isUltraShort = constraints.maxHeight < 155;
        final cardSize = isTablet
            ? LamaCardSize.lg
            : isUltraShort
                ? LamaCardSize.sm
                : LamaCardSize.md;
        final gap = constraints.maxWidth < 360
            ? 20.0
            : isTablet
                ? 48.0
                : 32.0;

        final discardedList = soloDiscardedValues ?? const <CardValue>[];

        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSoloEndspurt) ...[
                    Container(
                      constraints: BoxConstraints(
                        maxWidth: (constraints.maxWidth - 16)
                            .clamp(260.0, 560.0),
                      ),
                      margin: const EdgeInsets.only(bottom: 10),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: LamaColors.amber500.withAlpha(45),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: LamaColors.amber400.withAlpha(140),
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Text(
                            '⚡ Solo-Endspurt! Kein Nachziehen – jeder Wert nur 1× ablegbar!',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: LamaColors.amber300,
                              fontWeight: FontWeight.w800,
                              fontSize: 11.5,
                            ),
                          ),
                          if (discardedList.isNotEmpty) ...[
                            const SizedBox(height: 3),
                            Text(
                              'Bereits gelegt: ${discardedList.map((c) => c.shortLabel).join(', ')}',
                              textAlign: TextAlign.center,
                              style: const TextStyle(
                                color: LamaColors.slate200,
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildDrawPile(cardSize),
                      SizedBox(width: gap),
                      _buildDiscardPile(cardSize),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildDrawPile(LamaCardSize cardSize) {
    final emptyWidth = switch (cardSize) {
      LamaCardSize.lg => 96.0,
      LamaCardSize.sm => 40.0,
      _ => 68.0,
    };
    final emptyHeight = switch (cardSize) {
      LamaCardSize.lg => 144.0,
      LamaCardSize.sm => 60.0,
      _ => 102.0,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (drawPileCount > 0)
          Semantics(
            button: canDraw,
            enabled: canDraw,
            label:
                'Nachziehstapel, $drawPileCount ${drawPileCount == 1 ? 'Karte' : 'Karten'}',
            child: GestureDetector(
              key: const Key('table-draw-pile'),
              onTap: canDraw
                  ? () {
                      HapticFeedback.selectionClick();
                      onDrawCard();
                    }
                  : null,
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  if (drawPileCount > 2)
                    Transform.translate(
                      offset: const Offset(4, 4),
                      child: Opacity(
                        opacity: 0.45,
                        child: LamaCard(faceDown: true, size: cardSize),
                      ),
                    ),
                  if (drawPileCount > 1)
                    Transform.translate(
                      offset: const Offset(2, 2),
                      child: Opacity(
                        opacity: 0.75,
                        child: LamaCard(faceDown: true, size: cardSize),
                      ),
                    ),
                  Container(
                    decoration: canDraw
                        ? BoxDecoration(
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: [
                              BoxShadow(
                                color: LamaColors.blue400.withAlpha(155),
                                blurRadius: 16,
                                spreadRadius: 1.5,
                              ),
                            ],
                          )
                        : null,
                    child: LamaCard(faceDown: true, size: cardSize),
                  ),
                  Positioned(
                    bottom: -9,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: LamaColors.slate900,
                        borderRadius: BorderRadius.circular(999),
                        border: Border.all(
                          color: canDraw
                              ? LamaColors.blue400
                              : LamaColors.slate700,
                        ),
                      ),
                      child: Text(
                        '$drawPileCount ${drawPileCount == 1 ? 'Karte' : 'Karten'}',
                        style: const TextStyle(
                          color: LamaColors.slate200,
                          fontWeight: FontWeight.w900,
                          fontSize: 10.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          )
        else
          Container(
            width: emptyWidth,
            height: emptyHeight,
            alignment: Alignment.center,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: LamaColors.slate950.withAlpha(90),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: LamaColors.slate700,
                width: 1.5,
              ),
            ),
            child: const Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.layers_clear_rounded,
                  size: 18,
                  color: LamaColors.slate500,
                ),
                SizedBox(height: 3),
                Text(
                  'Leer',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: LamaColors.slate400,
                    fontWeight: FontWeight.w700,
                    fontSize: 10.5,
                  ),
                ),
              ],
            ),
          ),
        const SizedBox(height: 14),
        Text(
          isSoloEndspurt ? 'GESPERRT (SOLO)' : 'NACHZIEHEN',
          style: TextStyle(
            color: isSoloEndspurt ? LamaColors.amber400 : LamaColors.slate300,
            fontWeight: FontWeight.w800,
            fontSize: 10.5,
            letterSpacing: 0.7,
          ),
        ),
      ],
    );
  }

  Widget _buildDiscardPile(LamaCardSize cardSize) {
    final emptyWidth = switch (cardSize) {
      LamaCardSize.lg => 96.0,
      LamaCardSize.sm => 40.0,
      _ => 68.0,
    };
    final emptyHeight = switch (cardSize) {
      LamaCardSize.lg => 144.0,
      LamaCardSize.sm => 60.0,
      _ => 102.0,
    };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Stack(
          clipBehavior: Clip.none,
          alignment: Alignment.center,
          children: [
            if (discardPileCount > 1)
              Transform.translate(
                offset: const Offset(-3, 3),
                child: Transform.rotate(
                  angle: -0.07,
                  child: Opacity(
                    opacity: 0.45,
                    child: LamaCard(faceDown: true, size: cardSize),
                  ),
                ),
              ),
            if (topDiscardCard != null)
              LamaCard(
                key: const Key('top-discard-card'),
                value: topDiscardCard,
                size: cardSize,
              )
            else
              Container(
                width: emptyWidth,
                height: emptyHeight,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: LamaColors.slate950.withAlpha(90),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: LamaColors.slate700,
                    width: 1.5,
                  ),
                ),
                child: const Text(
                  'Ablage',
                  style: TextStyle(
                    color: LamaColors.slate400,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            Positioned(
              bottom: -9,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: LamaColors.slate900,
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: LamaColors.slate700),
                ),
                child: Text(
                  '$discardPileCount abgelegt',
                  style: const TextStyle(
                    color: LamaColors.slate300,
                    fontWeight: FontWeight.w800,
                    fontSize: 10.5,
                  ),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        const Text(
          'ABLAGESTAPEL',
          style: TextStyle(
            color: LamaColors.slate300,
            fontWeight: FontWeight.w800,
            fontSize: 10.5,
            letterSpacing: 0.7,
          ),
        ),
      ],
    );
  }
}
