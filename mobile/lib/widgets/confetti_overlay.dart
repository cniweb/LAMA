import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';
import 'package:lama_mobile/theme/lama_theme.dart';

/// Lightweight zero-dependency celebratory confetti burst using [CustomPainter].
/// Respects `MediaQuery.maybeOf(context)?.disableAnimations ?? false` (`AGENTS.md` §6.13).
class ConfettiOverlay extends StatefulWidget {
  const ConfettiOverlay({
    super.key,
    this.active = true,
  });

  final bool active;

  @override
  State<ConfettiOverlay> createState() => _ConfettiOverlayState();
}

class _ConfettiOverlayState extends State<ConfettiOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_ConfettiParticle> _particles;

  static const List<Color> _palette = [
    LamaColors.amber400,
    LamaColors.emerald400,
    LamaColors.pink400,
    LamaColors.yellow300,
    Color(0xFF38BDF8),
    Color(0xFFA78BFA),
    Colors.white,
  ];

  @override
  void initState() {
    super.initState();
    _particles = _generateParticles(72);
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    );
    if (widget.active) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final reduced =
            MediaQuery.maybeOf(context)?.disableAnimations ?? false;
        if (!reduced) {
          _controller.forward(from: 0.0);
        }
      });
    }
  }

  @override
  void didUpdateWidget(covariant ConfettiOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      final reduced = MediaQuery.maybeOf(context)?.disableAnimations ?? false;
      if (!reduced) {
        _controller.forward(from: 0.0);
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  List<_ConfettiParticle> _generateParticles(int count) {
    final rng = math.Random(42);
    return List.generate(count, (i) {
      final angle = -math.pi / 2 + (rng.nextDouble() - 0.5) * 1.45;
      final speed = 0.45 + rng.nextDouble() * 0.75;
      return _ConfettiParticle(
        originX: 0.25 + rng.nextDouble() * 0.5,
        originY: 0.55 + (rng.nextDouble() - 0.5) * 0.1,
        vx: math.cos(angle) * speed,
        vy: math.sin(angle) * speed,
        spin: (rng.nextDouble() - 0.5) * 10.0,
        size: 5.0 + rng.nextDouble() * 5.5,
        color: _palette[i % _palette.length],
        isCircle: i % 3 == 0,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final disableAnimations =
        MediaQuery.maybeOf(context)?.disableAnimations ?? false;
    if (!widget.active || disableAnimations) {
      return const SizedBox.shrink();
    }

    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          if (_controller.isDismissed || _controller.isCompleted) {
            return const SizedBox.shrink();
          }
          return CustomPaint(
            size: Size.infinite,
            painter: _ConfettiPainter(
              progress: _controller.value,
              particles: _particles,
            ),
          );
        },
      ),
    );
  }
}

class _ConfettiParticle {
  const _ConfettiParticle({
    required this.originX,
    required this.originY,
    required this.vx,
    required this.vy,
    required this.spin,
    required this.size,
    required this.color,
    required this.isCircle,
  });

  final double originX;
  final double originY;
  final double vx;
  final double vy;
  final double spin;
  final double size;
  final Color color;
  final bool isCircle;
}

class _ConfettiPainter extends CustomPainter {
  const _ConfettiPainter({
    required this.progress,
    required this.particles,
  });

  final double progress;
  final List<_ConfettiParticle> particles;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final t = progress;
    final fade = (1.0 - Curves.easeInExpo.transform(t)).clamp(0.0, 1.0);
    final paint = Paint()..style = PaintingStyle.fill;

    for (final p in particles) {
      final x = (p.originX + p.vx * t * 0.85) * size.width;
      final y =
          (p.originY + p.vy * t * 0.9 + 0.85 * t * t) * size.height;
      if (x < -20 || x > size.width + 20 || y > size.height + 20) continue;

      paint.color = p.color.withAlpha((fade * 235).round());
      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(p.spin * t);
      if (p.isCircle) {
        canvas.drawCircle(Offset.zero, p.size * 0.5, paint);
      } else {
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromCenter(
              center: Offset.zero,
              width: p.size,
              height: p.size * 0.58,
            ),
            const Radius.circular(1.5),
          ),
          paint,
        );
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
