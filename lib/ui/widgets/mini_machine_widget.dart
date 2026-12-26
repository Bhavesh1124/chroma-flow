import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/models/enums.dart';
import '../../services/theme_manager.dart';

/// Decorative animated miniature sorting machine displayed on the Home screen.
class MiniMachineWidget extends StatefulWidget {
  final AppThemeData theme;
  final bool reducedAnimations;

  const MiniMachineWidget({
    super.key,
    required this.theme,
    this.reducedAnimations = false,
  });

  @override
  State<MiniMachineWidget> createState() => _MiniMachineWidgetState();
}

class _MiniMachineWidgetState extends State<MiniMachineWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 7),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 240,
      height: 170,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = widget.reducedAnimations ? 0.15 : _controller.value;
          return CustomPaint(
            painter: _MiniMachinePainter(t: t, theme: widget.theme),
          );
        },
      ),
    );
  }
}

class _MiniMachinePainter extends CustomPainter {
  final double t;
  final AppThemeData theme;

  _MiniMachinePainter({required this.t, required this.theme});

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;

    // Soft machine base card
    final cardRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(8, 10, w - 16, h - 20),
      const Radius.circular(28),
    );
    canvas.drawShadow(Path()..addRRect(cardRect), Colors.black12, 10, true);
    canvas.drawRRect(cardRect, Paint()..color = theme.surface);

    //Rounded conveyor loop path
    final loop = Path();
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(38, 34, w - 76, h - 78),
      const Radius.circular(32),
    );
    loop.addRRect(trackRect);

    // Outer rail
    canvas.drawPath(
      loop,
      Paint()
        ..color = theme.trackRail
        ..style = PaintingStyle.stroke
        ..strokeWidth = 28
        ..strokeCap = StrokeCap.round,
    );
    // Inner track surface
    canvas.drawPath(
      loop,
      Paint()
        ..color = theme.trackBase
        ..style = PaintingStyle.stroke
        ..strokeWidth = 22
        ..strokeCap = StrokeCap.round,
    );

    // Center decorative switch dial
    final center = Offset(w / 2, h / 2 - 5);
    canvas.drawCircle(
      center,
      20,
      Paint()..color = theme.backgroundAccent,
    );
    canvas.drawCircle(
      center,
      16,
      Paint()..color = theme.surface,
    );
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate((t * 4).floor() * (math.pi / 2) * 0.5);
    final arrowPaint = Paint()
      ..color = theme.primaryButton
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    canvas.drawLine(const Offset(-7, 0), const Offset(7, 0), arrowPaint);
    canvas.drawLine(const Offset(2, -5), const Offset(7, 0), arrowPaint);
    canvas.drawLine(const Offset(2, 5), const Offset(7, 0), arrowPaint);
    canvas.restore();

    // Small decorative destination dots along the bottom
    final colors = [
      BallColor.coral,
      BallColor.yellow,
      BallColor.blue,
      BallColor.mint,
      BallColor.purple,
    ];
    for (int i = 0; i < colors.length; i++) {
      final bx = w / 2 - 56 + i * 28.0;
      final by = h - 22;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(bx, by), width: 18, height: 10),
          const Radius.circular(5),
        ),
        Paint()..color = theme.colorFor(colors[i]).withValues(alpha: 0.85),
      );
    }

    // Moving colored balls around the rounded loop
    final metrics = loop.computeMetrics().first;
    final len = metrics.length;
    for (int i = 0; i < colors.length; i++) {
      final frac = (t + i / colors.length) % 1.0;
      final tangent = metrics.getTangentForOffset(len * frac);
      if (tangent == null) continue;
      final pos = tangent.position;
      final col = theme.colorFor(colors[i]);

      // Soft shadow
      canvas.drawCircle(
        pos + const Offset(0, 2.5),
        10.5,
        Paint()..color = col.withValues(alpha: 0.25),
      );
      // Body
      canvas.drawCircle(pos, 10.5, Paint()..color = col);
      // Glossy highlight
      canvas.drawCircle(
        pos + const Offset(-3.2, -3.4),
        3.4,
        Paint()..color = Colors.white.withValues(alpha: 0.52),
      );
    }
  }

  @override
  bool shouldRepaint(covariant _MiniMachinePainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.theme.id != theme.id;
}
