import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/hint_solver.dart';
import '../../core/models/ball.dart';
import '../../core/models/cell.dart';
import '../../core/models/container_bin.dart';
import '../../core/models/enums.dart';
import '../../core/sorting_machine.dart';
import '../../services/theme_manager.dart';

class BoardPainter extends CustomPainter {
  final SortingMachine machine;
  final AppThemeData theme;
  final double moveProgress; // 0..1 interpolation for smooth ball motion
  final double pulsePhase; // 0..1 continuous gentle pulse for hint/rainbow
  final HintAction? activeHint;
  final bool colorBlindSymbols;
  final bool reducedAnimations;

  BoardPainter({
    required this.machine,
    required this.theme,
    required this.moveProgress,
    required this.pulsePhase,
    this.activeHint,
    this.colorBlindSymbols = false,
    this.reducedAnimations = false,
  });

  static double computeCellSize(Size size, int cols, int rows) {
    final maxW = (size.width - 16) / cols;
    final maxH = (size.height - 16) / rows;
    return math.min(maxW, maxH).clamp(32.0, 84.0);
  }

  static Offset computeOrigin(Size size, int cols, int rows, double cellSize) {
    return Offset(
      (size.width - cols * cellSize) / 2,
      (size.height - rows * cellSize) / 2,
    );
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cols = machine.level.cols;
    final rows = machine.level.rows;
    final cs = computeCellSize(size, cols, rows);
    final origin = computeOrigin(size, cols, rows, cs);

    // 1. Subtle recessed board tray behind walkable cells
    final trayRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(origin.dx - 8, origin.dy - 8, cols * cs + 16, rows * cs + 16),
      const Radius.circular(24),
    );
    canvas.drawRRect(trayRect, Paint()..color = theme.surface.withValues(alpha: 0.72));
    canvas.drawRRect(
      trayRect,
      Paint()
        ..color = theme.containerBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5,
    );

    // 2. Draw all grid tiles (conveyors, obstacles, exits, switches)
    for (final cell in machine.conveyor.allCells) {
      final rect = Rect.fromLTWH(
        origin.dx + cell.x * cs,
        origin.dy + cell.y * cs,
        cs,
        cs,
      );
      _drawCell(canvas, cell, rect, cs);
    }

    // 3. Draw active unsorted balls smoothly interpolated
    final t = reducedAnimations ? 1.0 : Curves.easeOutCubic.transform(moveProgress);
    for (final ball in machine.balls) {
      if (ball.sorted) continue;
      final bx = ball.prevX + (ball.x - ball.prevX) * t;
      final by = ball.prevY + (ball.y - ball.prevY) * t;
      final center = Offset(
        origin.dx + (bx + 0.5) * cs,
        origin.dy + (by + 0.5) * cs,
      );
      _drawBall(canvas, ball, center, cs * 0.34);
    }
  }

  void _drawCell(Canvas canvas, GridCell cell, Rect rect, double cs) {
    final pad = cs * 0.08;
    final inner = rect.deflate(pad);
    final rr = RRect.fromRectAndRadius(inner, Radius.circular(cs * 0.24));

    switch (cell.type) {
      case CellType.empty:
        return;

      case CellType.obstacle:
        canvas.drawRRect(rr, Paint()..color = theme.obstacleFill);
        canvas.save();
        canvas.clipRRect(rr);
        final stripePaint = Paint()
          ..color = theme.obstacleStripe
          ..strokeWidth = cs * 0.11;
        for (double d = -cs; d < cs * 2; d += cs * 0.28) {
          canvas.drawLine(
            Offset(inner.left + d, inner.bottom),
            Offset(inner.left + d + cs * 0.7, inner.top),
            stripePaint,
          );
        }
        canvas.restore();
        canvas.drawRRect(
          rr,
          Paint()
            ..color = theme.obstacleStripe
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        return;

      case CellType.spawn:
      case CellType.conveyor:
        canvas.drawRRect(rr, Paint()..color = theme.trackBase);
        canvas.drawRRect(
          rr,
          Paint()
            ..color = theme.trackRail
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        if (cell.type == CellType.spawn) {
          // Small top feeder accent dot
          canvas.drawCircle(
            inner.center,
            cs * 0.18,
            Paint()..color = theme.trackRail.withValues(alpha: 0.7),
          );
        }
        _drawArrow(canvas, inner.center, cell.dir, cs * 0.22, theme.trackArrow, 2.4);
        return;

      case CellType.exit:
        final ContainerBin? bin = machine.containerById(cell.containerId);
        final binColor = bin != null ? theme.colorFor(bin.color) : theme.trackRail;
        final isFull = bin?.isFull ?? false;
        final isLocked = bin?.isLocked ?? false;

        canvas.drawRRect(
          rr,
          Paint()
            ..color = isLocked
                ? theme.obstacleFill.withValues(alpha: 0.85)
                : binColor.withValues(alpha: isFull ? 0.38 : 0.22),
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..color = isLocked ? theme.secondaryText : binColor
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6,
        );

        if (isLocked) {
          _drawMiniLock(canvas, inner.center, cs * 0.22, theme.primaryText);
        } else if (isFull) {
          _drawMiniCheck(canvas, inner.center, cs * 0.23, binColor);
        } else {
          canvas.drawCircle(
            inner.center,
            cs * 0.16,
            Paint()..color = binColor.withValues(alpha: 0.75),
          );
        }
        return;

      case CellType.switchTile:
        final isHinted =
            activeHint != null && activeHint!.coordKey == cell.coordKey;
        final currentDir =
            machine.conveyor.directionAt(cell.x, cell.y) ?? cell.dir;

        // Hint pulsing glow ring
        if (isHinted) {
          final pulse = reducedAnimations
              ? 1.0
              : 0.5 + 0.5 * math.sin(pulsePhase * math.pi * 2);
          final glowRect = RRect.fromRectAndRadius(
            rect.deflate(cs * 0.01),
            Radius.circular(cs * 0.28),
          );
          canvas.drawRRect(
            glowRect,
            Paint()
              ..color = theme.primaryButton.withValues(alpha: 0.22 + 0.28 * pulse)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.0,
          );
        }

        // Tactile raised switch tile
        canvas.drawRRect(
          rr.shift(const Offset(0, 2.5)),
          Paint()..color = theme.switchRing.withValues(alpha: 0.14),
        );
        canvas.drawRRect(rr, Paint()..color = theme.surface);
        canvas.drawRRect(
          rr,
          Paint()
            ..color = isHinted ? theme.primaryButton : theme.switchRing
            ..style = PaintingStyle.stroke
            ..strokeWidth = isHinted ? 3.0 : 2.3,
        );

        // Inner soft dial circle
        canvas.drawCircle(
          inner.center,
          cs * 0.28,
          Paint()..color = theme.backgroundAccent,
        );

        // Crisp arrow indicator
        _drawArrow(
          canvas,
          inner.center,
          currentDir,
          cs * 0.22,
          isHinted ? theme.primaryButton : theme.primaryText,
          3.2,
        );
        return;
    }
  }

  void _drawBall(Canvas canvas, Ball ball, Offset center, double radius) {
    final rejectShake = (ball.rejectPulse && !reducedAnimations)
        ? math.sin(pulsePhase * math.pi * 8) * 2.2
        : 0.0;
    final c = center + Offset(rejectShake, 0);

    // Soft grounded shadow
    canvas.drawCircle(
      c + Offset(0, radius * 0.18),
      radius,
      Paint()..color = Colors.black.withValues(alpha: 0.16),
    );

    if (ball.isRainbow) {
      final sweep = SweepGradient(
        startAngle: pulsePhase * math.pi * 2,
        colors: const [
          ThemeManager.coral,
          ThemeManager.yellow,
          ThemeManager.mint,
          ThemeManager.blue,
          ThemeManager.purple,
          ThemeManager.coral,
        ],
      );
      canvas.drawCircle(
        c,
        radius,
        Paint()..shader = sweep.createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    } else {
      final col = theme.colorFor(ball.color);
      final grad = RadialGradient(
        center: const Alignment(-0.32, -0.35),
        radius: 0.95,
        colors: [
          Color.lerp(col, Colors.white, 0.26)!,
          col,
          Color.lerp(col, Colors.black, 0.12)!,
        ],
      );
      canvas.drawCircle(
        c,
        radius,
        Paint()..shader = grad.createShader(Rect.fromCircle(center: c, radius: radius)),
      );
    }

    // Specular glossy toy highlight
    canvas.drawCircle(
      c + Offset(-radius * 0.30, -radius * 0.32),
      radius * 0.26,
      Paint()..color = Colors.white.withValues(alpha: 0.56),
    );

    // Frozen ice overlay
    if (ball.isFrozen) {
      canvas.drawCircle(
        c,
        radius + 2.2,
        Paint()
          ..color = const Color(0xFFB3E5FC).withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        c,
        radius + 2.2,
        Paint()
          ..color = const Color(0xFF81D4FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      _drawText(canvas, '❄', c, radius * 0.95, Colors.white);
      return;
    }

    // Accessibility symbol or rainbow sparkle
    if (ball.isRainbow) {
      _drawText(canvas, '✦', c, radius * 0.85, Colors.white);
    } else if (colorBlindSymbols) {
      _drawText(
        canvas,
        ThemeManager.glyphLabel(ball.color),
        c + const Offset(0, 0.5),
        radius * 0.78,
        Colors.white.withValues(alpha: 0.95),
      );
    }
  }

  void _drawArrow(
    Canvas canvas,
    Offset center,
    Direction dir,
    double size,
    Color color,
    double strokeWidth,
  ) {
    canvas.save();
    canvas.translate(center.dx, center.dy);
    canvas.rotate(dir.angleRadians);
    final p = Paint()
      ..color = color
      ..strokeWidth = strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..style = PaintingStyle.stroke;

    canvas.drawLine(Offset(-size * 0.65, 0), Offset(size * 0.65, 0), p);
    canvas.drawLine(Offset(size * 0.10, -size * 0.52), Offset(size * 0.65, 0), p);
    canvas.drawLine(Offset(size * 0.10, size * 0.52), Offset(size * 0.65, 0), p);
    canvas.restore();
  }

  void _drawMiniLock(Canvas canvas, Offset center, double size, Color color) {
    final body = RRect.fromRectAndRadius(
      Rect.fromCenter(center: center + Offset(0, size * 0.22), width: size * 1.1, height: size * 0.88),
      Radius.circular(size * 0.2),
    );
    canvas.drawRRect(body, Paint()..color = color.withValues(alpha: 0.85));
    canvas.drawArc(
      Rect.fromCenter(center: center + Offset(0, -size * 0.15), width: size * 0.68, height: size * 0.72),
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = color.withValues(alpha: 0.85)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.4,
    );
  }

  void _drawMiniCheck(Canvas canvas, Offset center, double size, Color color) {
    final path = Path()
      ..moveTo(center.dx - size * 0.55, center.dy)
      ..lineTo(center.dx - size * 0.12, center.dy + size * 0.45)
      ..lineTo(center.dx + size * 0.62, center.dy - size * 0.42);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..strokeWidth = 3.2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..style = PaintingStyle.stroke,
    );
  }

  void _drawText(Canvas canvas, String text, Offset center, double fontSize, Color color) {
    final tp = TextPainter(
      text: TextSpan(
        text: text,
        style: TextStyle(
          fontSize: fontSize,
          color: color,
          fontWeight: FontWeight.bold,
          height: 1.0,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, center - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(covariant BoardPainter oldDelegate) => true;
}
