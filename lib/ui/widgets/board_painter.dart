import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/game_manager.dart';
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
  final double moveProgress;
  final double pulsePhase;
  final HintAction? activeHint;
  final List<BoardBurst> bursts;
  final bool colorBlindSymbols;
  final bool reducedAnimations;

  BoardPainter({
    required this.machine,
    required this.theme,
    required this.moveProgress,
    required this.pulsePhase,
    this.activeHint,
    this.bursts = const [],
    this.colorBlindSymbols = false,
    this.reducedAnimations = false,
  });

  static double computeCellSize(Size size, int cols, int rows) {
    final maxW = (size.width - 14) / cols;
    final maxH = (size.height - 14) / rows;
    return math.min(maxW, maxH).clamp(32.0, 82.0);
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

    // 1. Recessed board tray
    final trayRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(origin.dx - 8, origin.dy - 8, cols * cs + 16, rows * cs + 16),
      const Radius.circular(24),
    );
    canvas.drawRRect(trayRect, Paint()..color = theme.surface.withValues(alpha: 0.78));
    canvas.drawRRect(
      trayRect,
      Paint()
        ..color = theme.containerBorder
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.6,
    );

    // 2. Grid tiles
    for (final cell in machine.conveyor.allCells) {
      final rect = Rect.fromLTWH(
        origin.dx + cell.x * cs,
        origin.dy + cell.y * cs,
        cs,
        cs,
      );
      _drawCell(canvas, cell, rect, cs);
    }

    // 3. Expanding burst rings (paint splash, portal warp, bin fill, switch tap)
    if (!reducedAnimations) {
      final now = DateTime.now();
      for (final b in bursts) {
        final age = now.difference(b.createdAt).inMilliseconds / 550.0;
        if (age < 0 || age > 1) continue;
        final center = Offset(
          origin.dx + (b.x + 0.5) * cs,
          origin.dy + (b.y + 0.5) * cs,
        );
        final col = theme.colorFor(b.color);
        final radius = cs * (0.28 + age * 0.58);
        canvas.drawCircle(
          center,
          radius,
          Paint()
            ..color = col.withValues(alpha: (1.0 - age) * 0.55)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 4.0 * (1.0 - age) + 1.0,
        );
      }
    }

    // 4. Active unsorted balls with motion trails & squash/stretch
    final t = reducedAnimations ? 1.0 : Curves.easeOutCubic.transform(moveProgress);
    for (final ball in machine.balls) {
      if (ball.sorted) continue;
      final bx = ball.prevX + (ball.x - ball.prevX) * t;
      final by = ball.prevY + (ball.y - ball.prevY) * t;
      final center = Offset(
        origin.dx + (bx + 0.5) * cs,
        origin.dy + (by + 0.5) * cs,
      );
      final dx = (ball.x - ball.prevX).abs();
      final dy = (ball.y - ball.prevY).abs();
      final moving = !reducedAnimations && (dx + dy) > 0 && moveProgress < 0.92;

      if (moving) {
        final prevCenter = Offset(
          origin.dx + (ball.prevX + 0.5) * cs,
          origin.dy + (ball.prevY + 0.5) * cs,
        );
        canvas.drawLine(
          prevCenter,
          center,
          Paint()
            ..color = theme.colorFor(ball.color).withValues(alpha: 0.25)
            ..strokeWidth = cs * 0.36
            ..strokeCap = StrokeCap.round,
        );
      }

      _drawBall(canvas, ball, center, cs * 0.33, moving: moving, horiz: dx > dy);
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
      case CellType.bridge:
        canvas.drawRRect(rr, Paint()..color = theme.trackBase);
        canvas.drawRRect(
          rr,
          Paint()
            ..color = theme.trackRail
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5,
        );
        if (cell.type == CellType.spawn) {
          canvas.drawCircle(
            inner.center,
            cs * 0.18,
            Paint()..color = theme.trackRail.withValues(alpha: 0.7),
          );
        }
        _drawArrow(canvas, inner.center, cell.dir, cs * 0.21, theme.trackArrow, 2.4);
        return;

      case CellType.painter:
        final pCol = cell.paintColor != null
            ? theme.colorFor(cell.paintColor!)
            : ThemeManager.purple;
        final pulse = reducedAnimations
            ? 0.5
            : 0.5 + 0.5 * math.sin(pulsePhase * math.pi * 2);
        canvas.drawRRect(rr, Paint()..color = pCol.withValues(alpha: 0.22 + 0.10 * pulse));
        canvas.drawRRect(
          rr,
          Paint()
            ..color = pCol
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.6,
        );
        // Inner paint drop ring
        canvas.drawCircle(
          inner.center,
          cs * 0.24,
          Paint()..color = pCol.withValues(alpha: 0.85),
        );
        _drawText(canvas, '💧', inner.center, cs * 0.24, Colors.white);
        _drawArrow(canvas, inner.center + Offset(cell.dir.dx * cs * 0.27, cell.dir.dy * cs * 0.27),
            cell.dir, cs * 0.11, pCol, 2.0);
        return;

      case CellType.portal:
        final pCol = cell.isPortalOut
            ? ThemeManager.mint
            : ThemeManager.purple;
        final spin = reducedAnimations ? 0.0 : pulsePhase * math.pi * 2;
        canvas.drawRRect(rr, Paint()..color = pCol.withValues(alpha: 0.16));
        canvas.drawRRect(
          rr,
          Paint()
            ..color = pCol
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
        // Swirling vortex rings
        canvas.save();
        canvas.translate(inner.center.dx, inner.center.dy);
        canvas.rotate(cell.isPortalOut ? -spin : spin);
        final arcPaint = Paint()
          ..color = pCol
          ..strokeWidth = 2.8
          ..strokeCap = StrokeCap.round
          ..style = PaintingStyle.stroke;
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: cs * 0.23),
          0,
          math.pi * 1.15,
          false,
          arcPaint,
        );
        canvas.drawArc(
          Rect.fromCircle(center: Offset.zero, radius: cs * 0.13),
          math.pi,
          math.pi * 1.15,
          false,
          arcPaint..strokeWidth = 2.2,
        );
        canvas.restore();
        _drawText(
          canvas,
          cell.isPortalOut ? 'OUT' : 'IN',
          Offset(inner.center.dx, inner.bottom - cs * 0.11),
          cs * 0.14,
          pCol,
        );
        return;

      case CellType.buffer:
        final occupied = machine.ballAt(cell.x, cell.y) != null;
        final isHinted =
            activeHint != null && activeHint!.coordKey == cell.coordKey;
        final pulse = reducedAnimations
            ? 0.5
            : 0.5 + 0.5 * math.sin(pulsePhase * math.pi * 2);
        final accent = isHinted
            ? theme.primaryButton
            : occupied
                ? ThemeManager.yellow
                : theme.secondaryText;

        canvas.drawRRect(
          rr,
          Paint()
            ..color = occupied
                ? ThemeManager.yellow.withValues(alpha: 0.22 + 0.12 * pulse)
                : theme.backgroundAccent,
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..color = accent
            ..style = PaintingStyle.stroke
            ..strokeWidth = (occupied || isHinted) ? 2.8 : 1.8,
        );
        if (!occupied) {
          _drawText(canvas, 'HOLD', inner.center, cs * 0.16, theme.secondaryText);
        } else {
          _drawArrow(
            canvas,
            inner.center + Offset(cell.dir.dx * cs * 0.30, cell.dir.dy * cs * 0.30),
            cell.dir,
            cs * 0.12,
            const Color(0xFFD19B1D),
            2.4,
          );
        }
        return;

      case CellType.fragile:
        final broken = machine.conveyor.isBroken(cell.x, cell.y);
        if (broken) {
          canvas.drawRRect(rr, Paint()..color = theme.obstacleFill.withValues(alpha: 0.7));
          _drawText(canvas, '✕', inner.center, cs * 0.28, theme.secondaryText);
          return;
        }
        canvas.drawRRect(rr, Paint()..color = const Color(0xFFE0F7FA));
        canvas.drawRRect(
          rr,
          Paint()
            ..color = const Color(0xFF4DD0E1)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.0,
        );
        // Crack lines
        final crack = Paint()
          ..color = const Color(0xFF00ACC1)
          ..strokeWidth = 1.6;
        canvas.drawLine(inner.center + Offset(-cs * 0.22, -cs * 0.15), inner.center + Offset(0, cs * 0.04), crack);
        canvas.drawLine(inner.center + Offset(0, cs * 0.04), inner.center + Offset(cs * 0.20, -cs * 0.12), crack);
        canvas.drawLine(inner.center + Offset(0, cs * 0.04), inner.center + Offset(cs * 0.08, cs * 0.22), crack);
        _drawArrow(canvas, inner.center, cell.dir, cs * 0.18, const Color(0xFF00838F), 2.0);
        return;

      case CellType.keyTile:
        final collected = machine.collectedKeys.contains(cell.coordKey);
        canvas.drawRRect(
          rr,
          Paint()
            ..color = collected
                ? theme.trackBase
                : ThemeManager.yellow.withValues(alpha: 0.26),
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..color = collected ? theme.trackRail : const Color(0xFFD99A16)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.2,
        );
        if (!collected) {
          _drawText(canvas, '🔑', inner.center, cs * 0.30, Colors.white);
        } else {
          _drawArrow(canvas, inner.center, cell.dir, cs * 0.20, theme.trackArrow, 2.0);
        }
        return;

      case CellType.filter:
        final fCol = cell.paintColor != null
            ? theme.colorFor(cell.paintColor!)
            : ThemeManager.blue;
        canvas.drawRRect(rr, Paint()..color = fCol.withValues(alpha: 0.18));
        canvas.drawRRect(
          rr,
          Paint()
            ..color = fCol
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5,
        );
        // Primary match arrow (colored) + alt divert arrow (muted)
        _drawArrow(
          canvas,
          inner.center + Offset(cell.dir.dx * cs * 0.12, cell.dir.dy * cs * 0.12),
          cell.dir,
          cs * 0.20,
          fCol,
          2.8,
        );
        if (cell.altDir != null) {
          _drawArrow(
            canvas,
            inner.center + Offset(cell.altDir!.dx * cs * 0.18, cell.altDir!.dy * cs * 0.18),
            cell.altDir!,
            cs * 0.14,
            theme.secondaryText,
            2.0,
          );
        }
        return;

      case CellType.swapper:
        canvas.drawRRect(
          rr,
          Paint()..color = ThemeManager.coral.withValues(alpha: 0.18),
        );
        canvas.drawRRect(
          rr,
          Paint()
            ..color = ThemeManager.coral
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.4,
        );
        _drawText(canvas, '⇄', inner.center, cs * 0.34, ThemeManager.coral);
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
              ..color = theme.primaryButton.withValues(alpha: 0.22 + 0.30 * pulse)
              ..style = PaintingStyle.stroke
              ..strokeWidth = 4.0,
          );
        }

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

        canvas.drawCircle(
          inner.center,
          cs * 0.28,
          Paint()..color = theme.backgroundAccent,
        );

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

  void _drawBall(
    Canvas canvas,
    Ball ball,
    Offset center,
    double radius, {
    bool moving = false,
    bool horiz = true,
  }) {
    final rejectShake = (ball.rejectPulse && !reducedAnimations)
        ? math.sin(pulsePhase * math.pi * 8) * 2.2
        : 0.0;
    final c = center + Offset(rejectShake, 0);

    canvas.save();
    canvas.translate(c.dx, c.dy);
    if (moving) {
      canvas.scale(horiz ? 1.10 : 0.92, horiz ? 0.92 : 1.10);
    }

    canvas.drawCircle(
      Offset(0, radius * 0.18),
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
        Offset.zero,
        radius,
        Paint()..shader = sweep.createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      );
    } else {
      final col = theme.colorFor(ball.color);
      final grad = RadialGradient(
        center: const Alignment(-0.32, -0.35),
        radius: 0.95,
        colors: [
          Color.lerp(col, Colors.white, 0.28)!,
          col,
          Color.lerp(col, Colors.black, 0.14)!,
        ],
      );
      canvas.drawCircle(
        Offset.zero,
        radius,
        Paint()..shader = grad.createShader(Rect.fromCircle(center: Offset.zero, radius: radius)),
      );
    }

    canvas.drawCircle(
      Offset(-radius * 0.30, -radius * 0.32),
      radius * 0.26,
      Paint()..color = Colors.white.withValues(alpha: 0.56),
    );

    if (ball.isFrozen) {
      canvas.drawCircle(
        Offset.zero,
        radius + 2.2,
        Paint()..color = const Color(0xFFB3E5FC).withValues(alpha: 0.55),
      );
      canvas.drawCircle(
        Offset.zero,
        radius + 2.2,
        Paint()
          ..color = const Color(0xFF81D4FA)
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.4,
      );
      _drawText(canvas, '❄', Offset.zero, radius * 0.95, Colors.white);
      canvas.restore();
      return;
    }

    if (ball.isRainbow) {
      _drawText(canvas, '✦', Offset.zero, radius * 0.85, Colors.white);
    } else if (colorBlindSymbols) {
      _drawText(
        canvas,
        ThemeManager.glyphLabel(ball.color),
        const Offset(0, 0.5),
        radius * 0.78,
        Colors.white.withValues(alpha: 0.95),
      );
    }
    canvas.restore();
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
