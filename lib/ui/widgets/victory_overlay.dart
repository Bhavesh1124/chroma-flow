import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../services/theme_manager.dart';
import 'bounce_button.dart';

class VictoryOverlay extends StatefulWidget {
  final AppThemeData theme;
  final int levelId;
  final bool isDaily;
  final int starsEarned;
  final String rankTitle;
  final int winStreak;
  final int movesUsed;
  final int targetMoves;
  final int? bestMoves;
  final bool bonusHintAwarded;
  final bool hasNextLevel;
  final bool reducedAnimations;
  final VoidCallback onNext;
  final VoidCallback onReplay;
  final VoidCallback onHome;

  const VictoryOverlay({
    super.key,
    required this.theme,
    required this.levelId,
    required this.isDaily,
    required this.starsEarned,
    this.rankTitle = 'CLEARED!',
    this.winStreak = 0,
    required this.movesUsed,
    required this.targetMoves,
    this.bestMoves,
    required this.bonusHintAwarded,
    required this.hasNextLevel,
    required this.reducedAnimations,
    required this.onNext,
    required this.onReplay,
    required this.onHome,
  });

  @override
  State<VictoryOverlay> createState() => _VictoryOverlayState();
}

class _VictoryOverlayState extends State<VictoryOverlay>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: Duration(milliseconds: widget.reducedAnimations ? 200 : 1400),
    )..forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = widget.theme;
    return Material(
      color: Colors.black.withValues(alpha: 0.36),
      child: Stack(
        children: [
          if (!widget.reducedAnimations)
            Positioned.fill(
              child: IgnorePointer(
                child: AnimatedBuilder(
                  animation: _controller,
                  builder: (_, _) => CustomPaint(
                    painter: _ConfettiPainter(
                      progress: _controller.value,
                      theme: t,
                    ),
                  ),
                ),
              ),
            ),
          Center(
            child: Container(
              width: 310,
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 26),
              decoration: BoxDecoration(
                color: t.surface,
                borderRadius: BorderRadius.circular(32),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.14),
                    blurRadius: 24,
                    offset: const Offset(0, 12),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    widget.isDaily ? 'Daily Complete!' : 'Level ${widget.levelId} Clear!',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: t.primaryText,
                    ),
                  ),
                  const SizedBox(height: 16),
                  AnimatedBuilder(
                    animation: _controller,
                    builder: (_, _) {
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: List.generate(3, (i) {
                          final earned = i < widget.starsEarned;
                          final start = i * 0.2;
                          final p = ((_controller.value - start) / 0.35).clamp(0.0, 1.0);
                          final scale = widget.reducedAnimations
                              ? 1.0
                              : Curves.elasticOut.transform(p);
                          return Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: Transform.scale(
                              scale: earned ? (0.3 + 0.7 * scale) : 0.9,
                              child: Icon(
                                Icons.star_rounded,
                                size: i == 1 ? 58 : 48,
                                color: earned
                                    ? ThemeManager.yellow
                                    : t.trackRail,
                              ),
                            ),
                          );
                        }),
                      );
                    },
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
                    decoration: BoxDecoration(
                      color: t.background,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        _stat('Moves', '${widget.movesUsed}', t),
                        Container(width: 1, height: 28, color: t.containerBorder),
                        _stat('Target', '${widget.targetMoves}', t),
                        if (widget.bestMoves != null) ...[
                          Container(width: 1, height: 28, color: t.containerBorder),
                          _stat('Best', '${widget.bestMoves}', t),
                        ],
                      ],
                    ),
                  ),
                  if (widget.bonusHintAwarded) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                      decoration: BoxDecoration(
                        color: ThemeManager.mint.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.lightbulb_rounded, size: 16, color: ThemeManager.mint),
                          SizedBox(width: 6),
                          Text(
                            '+1 Bonus Hint Earned!',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF2B8C6C),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 22),
                  if (widget.hasNextLevel && !widget.isDaily)
                    BounceButton(
                      onTap: widget.onNext,
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        decoration: BoxDecoration(
                          color: t.primaryButton,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Center(
                          child: Text(
                            'NEXT LEVEL',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Colors.white,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: BounceButton(
                          onTap: widget.onReplay,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: t.backgroundAccent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Center(
                              child: Text(
                                'Replay',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: t.primaryText,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: BounceButton(
                          onTap: widget.onHome,
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            decoration: BoxDecoration(
                              color: t.backgroundAccent,
                              borderRadius: BorderRadius.circular(18),
                            ),
                            child: Center(
                              child: Text(
                                'Home',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: t.primaryText,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _stat(String label, String value, AppThemeData t) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w800,
            color: t.primaryText,
          ),
        ),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: t.secondaryText,
          ),
        ),
      ],
    );
  }
}

class _ConfettiPainter extends CustomPainter {
  final double progress;
  final AppThemeData theme;

  _ConfettiPainter({required this.progress, required this.theme});

  @override
  void paint(Canvas canvas, Size size) {
    final rng = math.Random(42);
    final colors = [
      ThemeManager.coral,
      ThemeManager.yellow,
      ThemeManager.blue,
      ThemeManager.mint,
      ThemeManager.purple,
    ];
    for (int i = 0; i < 60; i++) {
      final startX = size.width * (0.08 + 0.84 * rng.nextDouble());
      final speed = 0.6 + rng.nextDouble() * 0.8;
      final drift = (rng.nextDouble() - 0.5) * 60;
      final rot = progress * (3 + rng.nextDouble() * 4);
      final x = startX + drift * progress;
      final y = size.height * (-0.08 + progress * speed * 1.15);
      final alpha = (1.0 - progress * 0.7).clamp(0.0, 1.0);
      final col = colors[i % colors.length].withValues(alpha: alpha);

      canvas.save();
      canvas.translate(x, y);
      canvas.rotate(rot);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset.zero, width: 9, height: 5),
          const Radius.circular(2),
        ),
        Paint()..color = col,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ConfettiPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
