import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';

enum LamaChipSize { sm, md, lg }

/// Renders white (1), black (10), and pink (20) penalty chips plus total score badge.
/// Matches `frontend/src/components/ChipDisplay.tsx`.
class ChipDisplay extends StatelessWidget {
  const ChipDisplay({
    super.key,
    required this.chips,
    this.totalScore,
    this.size = LamaChipSize.md,
    this.interactive = false,
    this.showScoreBadge = true,
    this.onSelectChip,
  });

  final ChipCount chips;
  final int? totalScore;
  final LamaChipSize size;
  final bool interactive;
  final bool showScoreBadge;
  final ValueChanged<ChipType>? onSelectChip;

  @override
  Widget build(BuildContext context) {
    final score = totalScore ?? chips.totalPoints;
    final diameter = switch (size) {
      LamaChipSize.sm => 22.0,
      LamaChipSize.md => 30.0,
      LamaChipSize.lg => 42.0,
    };
    final fontSize = switch (size) {
      LamaChipSize.sm => 10.0,
      LamaChipSize.md => 12.0,
      LamaChipSize.lg => 15.0,
    };
    final countFontSize = switch (size) {
      LamaChipSize.sm => 11.5,
      LamaChipSize.md => 13.0,
      LamaChipSize.lg => 15.0,
    };
    final spacing = size == LamaChipSize.sm ? 6.0 : 10.0;

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (chips.pink > 0 || interactive) ...[
          _ChipGroup(
            label: '20',
            count: chips.pink,
            diameter: diameter,
            fontSize: fontSize,
            countFontSize: countFontSize,
            fillColor: LamaColors.pink500,
            ringColor: LamaColors.pink300,
            textColor: LamaColors.pink950,
            tooltip: 'Pinke Chips (je 20 Minuspunkte)',
            interactive: interactive,
            onTap: () => _handleTap(ChipType.pink, chips.pink),
          ),
          SizedBox(width: spacing),
        ],
        _ChipGroup(
          label: '10',
          count: chips.black,
          diameter: diameter,
          fontSize: fontSize,
          countFontSize: countFontSize,
          fillColor: LamaColors.slate900,
          ringColor: LamaColors.slate400,
          textColor: LamaColors.amber400,
          tooltip: 'Schwarze Chips (je 10 Minuspunkte)',
          interactive: interactive,
          onTap: () => _handleTap(ChipType.black, chips.black),
        ),
        SizedBox(width: spacing),
        _ChipGroup(
          label: '1',
          count: chips.white,
          diameter: diameter,
          fontSize: fontSize,
          countFontSize: countFontSize,
          fillColor: LamaColors.slate100,
          ringColor: LamaColors.slate300,
          textColor: LamaColors.slate900,
          tooltip: 'Weiße Chips (je 1 Minuspunkt)',
          interactive: interactive,
          onTap: () => _handleTap(ChipType.white, chips.white),
        ),
        if (showScoreBadge) ...[
          SizedBox(width: spacing),
          Container(
            padding: EdgeInsets.symmetric(
              horizontal: size == LamaChipSize.sm ? 7 : 9,
              vertical: size == LamaChipSize.sm ? 2.5 : 3.5,
            ),
            decoration: BoxDecoration(
              color: LamaColors.rose950.withAlpha(210),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(
                color: LamaColors.rose500.withAlpha(110),
              ),
            ),
            child: Text(
              '$score Pkt.',
              style: TextStyle(
                color: LamaColors.rose300,
                fontWeight: FontWeight.w800,
                fontSize: size == LamaChipSize.sm ? 11 : 12.5,
                height: 1.1,
              ),
            ),
          ),
        ],
      ],
    );
  }

  void _handleTap(ChipType type, int count) {
    if (!interactive || count <= 0) return;
    HapticFeedback.mediumImpact();
    onSelectChip?.call(type);
  }
}

class _ChipGroup extends StatelessWidget {
  const _ChipGroup({
    required this.label,
    required this.count,
    required this.diameter,
    required this.fontSize,
    required this.countFontSize,
    required this.fillColor,
    required this.ringColor,
    required this.textColor,
    required this.tooltip,
    required this.interactive,
    required this.onTap,
  });

  final String label;
  final int count;
  final double diameter;
  final double fontSize;
  final double countFontSize;
  final Color fillColor;
  final Color ringColor;
  final Color textColor;
  final String tooltip;
  final bool interactive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final enabled = interactive && count > 0;
    final dimmed = interactive && count == 0;

    Widget token = CustomPaint(
      foregroundPainter: _DashedChipRingPainter(ringColor: ringColor),
      child: Container(
        width: diameter,
        height: diameter,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: fillColor,
          shape: BoxShape.circle,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(90),
              blurRadius: 4,
              offset: const Offset(0, 1.5),
            ),
          ],
        ),
        child: Text(
          label,
          style: TextStyle(
            color: textColor,
            fontSize: fontSize,
            fontWeight: FontWeight.w900,
            height: 1.0,
          ),
        ),
      ),
    );

    if (dimmed) {
      token = Opacity(opacity: 0.35, child: token);
    }

    if (enabled) {
      token = GestureDetector(
        onTap: onTap,
        child: token,
      );
    }

    return Tooltip(
      message: tooltip,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          token,
          const SizedBox(width: 3.5),
          Text(
            '×$count',
            style: TextStyle(
              color: LamaColors.slate200,
              fontSize: countFontSize,
              fontWeight: FontWeight.w800,
              height: 1.0,
            ),
          ),
        ],
      ),
    );
  }
}

class _DashedChipRingPainter extends CustomPainter {
  const _DashedChipRingPainter({required this.ringColor});

  final Color ringColor;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = ringColor
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.6;
    final radius = (math.min(size.width, size.height) / 2) - 1.5;
    final center = Offset(size.width / 2, size.height / 2);
    const segments = 8;
    const sweep = (2 * math.pi) / (segments * 2);
    for (int i = 0; i < segments; i++) {
      final startAngle = i * 2 * sweep;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        startAngle,
        sweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _DashedChipRingPainter oldDelegate) =>
      oldDelegate.ringColor != ringColor;
}
