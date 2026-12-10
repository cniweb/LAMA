import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:lama_mobile/models/lama_models.dart';
import 'package:lama_mobile/theme/lama_theme.dart';

/// Explicit card size tiers matching `Card.tsx` (`AGENTS.md` §6.21).
enum LamaCardSize {
  /// Dedicated 28x40 mini-card for Round Summary: hides corner markers & sub-labels
  /// so special cards (`L`, `PL`, `GL`, `SK`, `D2`, `GF`) never overflow!
  xxs,
  xs,
  sm,
  md,
  lg,
}

@immutable
class _CardMetrics {
  const _CardMetrics({
    required this.width,
    required this.height,
    required this.radius,
    required this.borderWidth,
    required this.padding,
    required this.cornerFontSize,
    required this.centerFontSize,
    required this.subLabelFontSize,
  });

  final double width;
  final double height;
  final double radius;
  final double borderWidth;
  final double padding;
  final double cornerFontSize;
  final double centerFontSize;
  final double subLabelFontSize;
}

_CardMetrics _metricsFor(LamaCardSize size) {
  return switch (size) {
    LamaCardSize.xxs => const _CardMetrics(
        width: 28,
        height: 40,
        radius: 5,
        borderWidth: 1.2,
        padding: 2,
        cornerFontSize: 9,
        centerFontSize: 13,
        subLabelFontSize: 7,
      ),
    LamaCardSize.xs => const _CardMetrics(
        width: 50,
        height: 76,
        radius: 9,
        borderWidth: 2.0,
        padding: 4.5,
        cornerFontSize: 11,
        centerFontSize: 20,
        subLabelFontSize: 7.5,
      ),
    LamaCardSize.sm => const _CardMetrics(
        width: 40,
        height: 60,
        radius: 7,
        borderWidth: 1.6,
        padding: 3.5,
        cornerFontSize: 10,
        centerFontSize: 16,
        subLabelFontSize: 6.5,
      ),
    LamaCardSize.md => const _CardMetrics(
        width: 68,
        height: 102,
        radius: 12,
        borderWidth: 2.8,
        padding: 6,
        cornerFontSize: 13,
        centerFontSize: 26,
        subLabelFontSize: 9,
      ),
    LamaCardSize.lg => const _CardMetrics(
        width: 96,
        height: 144,
        radius: 16,
        borderWidth: 3.5,
        padding: 8,
        cornerFontSize: 16,
        centerFontSize: 36,
        subLabelFontSize: 11,
      ),
  };
}

/// Interactive or display LAMA card supporting all 18 [CardValue] variants and face-down backs.
class LamaCard extends StatefulWidget {
  const LamaCard({
    super.key,
    this.value,
    this.faceDown = false,
    this.playable = false,
    this.disabled = false,
    this.size = LamaCardSize.md,
    this.onTap,
    this.onPlay,
    this.semanticLabel,
  });

  final CardValue? value;
  final bool faceDown;
  final bool playable;
  final bool disabled;
  final LamaCardSize size;
  final VoidCallback? onTap;
  final ValueChanged<CardValue>? onPlay;
  final String? semanticLabel;

  @override
  State<LamaCard> createState() => _LamaCardState();
}

class _LamaCardState extends State<LamaCard> {
  bool _pressed = false;

  bool get _isInteractive =>
      !widget.disabled &&
      widget.playable &&
      (widget.onTap != null || (widget.onPlay != null && widget.value != null));

  void _handleTap() {
    if (!_isInteractive) return;
    HapticFeedback.lightImpact();
    if (widget.onTap != null) {
      widget.onTap!();
    } else if (widget.value != null) {
      widget.onPlay?.call(widget.value!);
    }
  }

  @override
  Widget build(BuildContext context) {
    final metrics = _metricsFor(widget.size);
    final isCompact = widget.size == LamaCardSize.xxs;
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    final animDuration =
        disableAnimations ? Duration.zero : const Duration(milliseconds: 160);

    if (widget.faceDown || widget.value == null) {
      return _buildFaceDown(metrics, isCompact);
    }

    final cardValue = widget.value!;
    final style = cardVisualStyleFor(cardValue);
    final borderRadius = BorderRadius.circular(metrics.radius);
    final liftFraction = (!disableAnimations &&
            widget.playable &&
            !widget.disabled)
        ? (_pressed ? -3.0 : -7.0) / metrics.height
        : 0.0;
    final scale =
        (!disableAnimations && _pressed && _isInteractive) ? 0.96 : 1.0;

    Widget cardBody = AnimatedSlide(
      duration: animDuration,
      curve: Curves.easeOutCubic,
      offset: Offset(0, liftFraction),
      child: AnimatedScale(
        duration: animDuration,
        curve: Curves.easeOutCubic,
        scale: scale,
        child: AnimatedContainer(
          duration: animDuration,
          curve: Curves.easeOutCubic,
          width: metrics.width,
          height: metrics.height,
          decoration: BoxDecoration(
            color: style.background,
            borderRadius: borderRadius,
            border: Border.all(
              color: widget.playable && !widget.disabled
                  ? LamaColors.playableGlow
                  : style.border,
              width: metrics.borderWidth,
            ),
            boxShadow: [
              if (widget.playable && !widget.disabled)
                BoxShadow(
                  color: LamaColors.playableGlow.withAlpha(155),
                  blurRadius: 12,
                  spreadRadius: 1.5,
                ),
              BoxShadow(
                color: Colors.black.withAlpha(90),
                blurRadius: isCompact ? 3 : 6,
                offset: Offset(0, isCompact ? 1.5 : 3),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(
              (metrics.radius - metrics.borderWidth).clamp(1.0, metrics.radius),
            ),
            child: Padding(
              padding: EdgeInsets.all(metrics.padding),
              child: isCompact
                  ? Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _buildCompactCenter(cardValue, style, metrics),
                      ),
                    )
                  : Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Align(
                          alignment: Alignment.topLeft,
                          child: _buildCornerMarker(cardValue, style, metrics),
                        ),
                        Expanded(
                          child: Center(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child:
                                  _buildFullCenter(cardValue, style, metrics),
                            ),
                          ),
                        ),
                        Align(
                          alignment: Alignment.bottomRight,
                          child: Transform.rotate(
                            angle: 3.141592653589793,
                            child: _buildCornerMarker(
                              cardValue,
                              style,
                              metrics,
                              showStar: false,
                            ),
                          ),
                        ),
                      ],
                    ),
            ),
          ),
        ),
      ),
    );

    if (widget.disabled) {
      cardBody = Opacity(opacity: 0.42, child: cardBody);
    }

    final tooltip = _tooltipFor(cardValue);

    Widget result = Semantics(
      button: _isInteractive,
      enabled: !widget.disabled,
      label: widget.semanticLabel ?? tooltip,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: _isInteractive ? (_) => setState(() => _pressed = true) : null,
        onTapUp: _isInteractive ? (_) => setState(() => _pressed = false) : null,
        onTapCancel:
            _isInteractive ? () => setState(() => _pressed = false) : null,
        onTap: _isInteractive ? _handleTap : null,
        child: cardBody,
      ),
    );

    if (!isCompact) {
      result = Tooltip(
        message: tooltip,
        waitDuration: const Duration(milliseconds: 450),
        child: result,
      );
    }

    return result;
  }

  Widget _buildFaceDown(_CardMetrics metrics, bool isCompact) {
    final borderRadius = BorderRadius.circular(metrics.radius);
    return Container(
      width: metrics.width,
      height: metrics.height,
      decoration: BoxDecoration(
        borderRadius: borderRadius,
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            LamaColors.indigo900,
            LamaColors.indigo950,
            LamaColors.slate900,
          ],
        ),
        border: Border.all(
          color: LamaColors.indigo400.withAlpha(135),
          width: metrics.borderWidth,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withAlpha(90),
            blurRadius: isCompact ? 2 : 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: borderRadius,
        child: Padding(
          padding: EdgeInsets.all(isCompact ? 2 : 4),
          child: Container(
            decoration: BoxDecoration(
              borderRadius:
                  BorderRadius.circular((metrics.radius - 3).clamp(2.0, 12.0)),
              border: Border.all(
                color: LamaColors.indigo300.withAlpha(75),
                width: 1,
              ),
              color: LamaColors.indigo950.withAlpha(100),
            ),
            alignment: Alignment.center,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                '🦙',
                style: TextStyle(
                  fontSize: isCompact ? 11 : metrics.cornerFontSize + 2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCompactCenter(
    CardValue value,
    CardVisualStyle style,
    _CardMetrics metrics,
  ) {
    if (value.isLlamaGroup) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '🦙',
            style: TextStyle(fontSize: metrics.centerFontSize, height: 1.0),
          ),
          if (value.isPinkLama || value.isGoldenLama)
            Text(
              '★',
              style: TextStyle(
                fontSize: 8,
                fontWeight: FontWeight.w900,
                color: value.isPinkLama
                    ? const Color(0xFFDB2777)
                    : const Color(0xFFA16207),
              ),
            ),
        ],
      );
    }

    if (value.isPlusCard) {
      return RichText(
        text: TextSpan(
          style: TextStyle(
            fontSize: metrics.centerFontSize,
            fontWeight: FontWeight.w900,
            color: style.foreground,
            height: 1.0,
          ),
          children: [
            TextSpan(text: '${value.baseNumber}'),
            const TextSpan(
              text: '+',
              style: TextStyle(color: LamaColors.emerald600),
            ),
          ],
        ),
      );
    }

    return Text(
      _primaryGlyph(value),
      style: TextStyle(
        fontSize: metrics.centerFontSize,
        fontWeight: FontWeight.w900,
        color: style.foreground,
        height: 1.0,
      ),
    );
  }

  Widget _buildCornerMarker(
    CardValue value,
    CardVisualStyle style,
    _CardMetrics metrics, {
    bool showStar = true,
  }) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          _primaryGlyph(value),
          style: TextStyle(
            fontSize: metrics.cornerFontSize,
            fontWeight: FontWeight.w900,
            color: style.foreground,
            height: 1.0,
          ),
        ),
        if (value.isPlusCard)
          Text(
            '+',
            style: TextStyle(
              fontSize: metrics.cornerFontSize,
              fontWeight: FontWeight.w900,
              color: LamaColors.emerald600,
              height: 1.0,
            ),
          ),
        if (showStar && value.isPinkLama)
          Text(
            '★',
            style: TextStyle(
              fontSize: metrics.cornerFontSize * 0.75,
              fontWeight: FontWeight.w900,
              color: const Color(0xFFDB2777),
              height: 1.0,
            ),
          ),
        if (showStar && value.isGoldenLama)
          Text(
            '★',
            style: TextStyle(
              fontSize: metrics.cornerFontSize * 0.75,
              fontWeight: FontWeight.w900,
              color: const Color(0xFFA16207),
              height: 1.0,
            ),
          ),
      ],
    );
  }

  Widget _buildFullCenter(
    CardValue value,
    CardVisualStyle style,
    _CardMetrics metrics,
  ) {
    if (value.isLlamaGroup) {
      final badgeText = value.isPinkLama
          ? 'PINK'
          : value.isGoldenLama
              ? 'GOLD'
              : 'LAMA';
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            '🦙',
            style: TextStyle(
              fontSize: metrics.centerFontSize,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: style.badgeBackground ?? Colors.black12,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              badgeText,
              style: TextStyle(
                fontSize: metrics.subLabelFontSize,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.6,
                color: style.foreground,
              ),
            ),
          ),
        ],
      );
    }

    if (value.isActionCard) {
      final actionLabel = value.isSkip
          ? 'SKIP'
          : value.isDrawTwo
              ? 'ZIEH 2'
              : 'GIFT';
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            _primaryGlyph(value),
            style: TextStyle(
              fontSize: metrics.centerFontSize * 0.9,
              fontWeight: FontWeight.w900,
              color: style.foreground,
              height: 1.05,
            ),
          ),
          const SizedBox(height: 2),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
            decoration: BoxDecoration(
              color: style.badgeBackground ?? Colors.black12,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              actionLabel,
              style: TextStyle(
                fontSize: metrics.subLabelFontSize,
                fontWeight: FontWeight.w900,
                letterSpacing: 0.5,
                color: style.foreground,
              ),
            ),
          ),
        ],
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Text(
          _primaryGlyph(value),
          style: TextStyle(
            fontSize: metrics.centerFontSize,
            fontWeight: FontWeight.w900,
            color: style.foreground,
            height: 1.0,
          ),
        ),
        if (value.isPlusCard)
          Text(
            '+',
            style: TextStyle(
              fontSize: metrics.centerFontSize * 0.85,
              fontWeight: FontWeight.w900,
              color: LamaColors.emerald600,
              height: 1.0,
            ),
          ),
      ],
    );
  }

  static String _primaryGlyph(CardValue value) {
    if (value.isLlamaGroup) return '🦙';
    if (value.isSkip) return '⛔';
    if (value.isDrawTwo) return '+2';
    if (value.isGift) return '🎁';
    if (value.baseNumber != null) return '${value.baseNumber}';
    return value.shortLabel;
  }

  static String _tooltipFor(CardValue value) {
    if (value.isGoldenLama) {
      return 'Goldenes Lama (Joker + Reset, 30 Minuspunkte)';
    }
    if (value.isPinkLama) {
      return 'Pinkes Lama (Joker, 20 Minuspunkte)';
    }
    if (value == CardValue.lama) {
      return 'Lama (10 Minuspunkte)';
    }
    if (value.isSkip) {
      return 'Skip: nächster Spieler wird übersprungen';
    }
    if (value.isDrawTwo) {
      return 'Zieh 2: nächster Spieler zieht 2 und setzt aus';
    }
    if (value.isGift) {
      return 'Gift: höchste Handkarte geht an den Spieler mit den wenigsten Karten';
    }
    if (value.isPlusCard) {
      return '${value.shortLabel} (Pluskarte: Extra-Zug)';
    }
    return 'Karte ${value.shortLabel}';
  }
}
