import 'package:flutter/material.dart';

import '../../core/game_manager.dart';
import '../../core/models/enums.dart';
import '../../services/theme_manager.dart';
import '../widgets/board_painter.dart';
import '../widgets/bounce_button.dart';
import '../widgets/container_widget.dart';
import '../widgets/pause_overlay.dart';
import '../widgets/victory_overlay.dart';
import 'settings_screen.dart';
import 'shop_sheet.dart';

class GameplayScreen extends StatefulWidget {
  final GameManager gameManager;

  const GameplayScreen({super.key, required this.gameManager});

  @override
  State<GameplayScreen> createState() => _GameplayScreenState();
}

class _GameplayScreenState extends State<GameplayScreen>
    with TickerProviderStateMixin {
  late final AnimationController _moveAnim;
  late final AnimationController _pulseAnim;
  int _lastTickSeen = -1;

  @override
  void initState() {
    super.initState();
    _moveAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 220),
      value: 1.0,
    );
    _pulseAnim = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1400),
    )..repeat();
    widget.gameManager.addListener(_onManagerUpdate);
  }

  void _onManagerUpdate() {
    if (!mounted) return;
    if (widget.gameManager.tickVersion != _lastTickSeen) {
      _lastTickSeen = widget.gameManager.tickVersion;
      _moveAnim.forward(from: 0.0);
    }
    setState(() {});
  }

  @override
  void dispose() {
    widget.gameManager.removeListener(_onManagerUpdate);
    _moveAnim.dispose();
    _pulseAnim.dispose();
    super.dispose();
  }

  void _handleBoardTap(TapUpDetails details, Size size) {
    final m = widget.gameManager.machine;
    if (m == null) return;
    final cs = BoardPainter.computeCellSize(size, m.level.cols, m.level.rows);
    final origin =
        BoardPainter.computeOrigin(size, m.level.cols, m.level.rows, cs);
    final gx = ((details.localPosition.dx - origin.dx) / cs).floor();
    final gy = ((details.localPosition.dy - origin.dy) / cs).floor();
    if (!m.conveyor.isInBounds(gx, gy)) return;
    widget.gameManager.tapTile(gx, gy);
  }

  @override
  Widget build(BuildContext context) {
    final gm = widget.gameManager;
    final m = gm.machine;
    final t = gm.theme;

    if (m == null) {
      return Scaffold(backgroundColor: t.background, body: const SizedBox());
    }

    final level = m.level;
    final hasNext =
        !level.isDaily && level.id < gm.levelManager.totalLevels;

    return PopScope(
      onPopInvokedWithResult: (_, _) => gm.exitToMenu(),
      child: Scaffold(
        backgroundColor: t.background,
        body: Stack(
          children: [
            SafeArea(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                child: Column(
                  children: [
                    // TOP BAR
                    Row(
                      children: [
                        _iconBtn(Icons.arrow_back_rounded, t, () {
                          gm.audioManager.playTap();
                          gm.exitToMenu();
                          Navigator.of(context).pop();
                        }),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Column(
                            children: [
                              Text(
                                level.isDaily
                                    ? 'DAILY PUZZLE'
                                    : 'LEVEL ${level.id}',
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.8,
                                  color: t.primaryText,
                                ),
                              ),
                              Text(
                                level.mechanicBadge != null
                                    ? '${level.title} · ${level.mechanicBadge}'
                                    : level.title,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: t.secondaryText,
                                ),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 10),
                        _iconBtn(Icons.pause_rounded, t, () {
                          gm.audioManager.playTap();
                          gm.pause();
                        }),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // STATUS AREA (Moves, Target, Mistakes/Speed, Progress)
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: t.containerBorder),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _hudStat(
                                gm.movesRemaining != null ? 'LEFT' : 'MOVES',
                                gm.movesRemaining != null
                                    ? '${gm.movesRemaining}'
                                    : '${m.moves}',
                                t,
                                accent: (gm.movesRemaining != null &&
                                        gm.movesRemaining! <= 2)
                                    ? ThemeManager.coral
                                    : null,
                              ),
                              _hudStat(
                                'TARGET',
                                '${level.targetMoves}',
                                t,
                                accent: m.moves <= level.targetMoves
                                    ? ThemeManager.mint
                                    : ThemeManager.coral,
                              ),
                              _hudStat(
                                'SORTED',
                                '${m.sortedCount}/${m.totalBalls}',
                                t,
                              ),
                              BounceButton(
                                onTap: gm.cycleFlowSpeed,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 9, vertical: 5),
                                  decoration: BoxDecoration(
                                    color: gm.flowSpeed == FlowSpeed.fast
                                        ? ThemeManager.coral.withValues(alpha: 0.16)
                                        : gm.flowSpeed == FlowSpeed.step
                                            ? ThemeManager.purple.withValues(alpha: 0.16)
                                            : t.backgroundAccent,
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    gm.flowSpeed.label,
                                    style: TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w900,
                                      color: t.primaryText,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          if (gm.maxMistakes != null) ...[
                            const SizedBox(height: 5),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(gm.maxMistakes!, (i) {
                                final lost = i < m.mistakes;
                                return Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 3),
                                  child: Icon(
                                    Icons.favorite_rounded,
                                    size: 16,
                                    color: lost ? t.trackRail : ThemeManager.coral,
                                  ),
                                );
                              }),
                            ),
                          ],
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(6),
                            child: LinearProgressIndicator(
                              value: m.progress,
                              minHeight: 7,
                              backgroundColor: t.trackBase,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                ThemeManager.mint,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Tutorial / Status Banner
                    if (gm.statusBanner != null || level.tutorialText != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: t.primaryButton.withValues(alpha: 0.10),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Text(
                          gm.statusBanner ?? level.tutorialText!,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: t.primaryText,
                          ),
                        ),
                      ),
                    ],

                    const SizedBox(height: 10),

                    // MAIN GAME BOARD
                    Expanded(
                      child: LayoutBuilder(
                        builder: (context, constraints) {
                          final size = Size(
                            constraints.maxWidth,
                            constraints.maxHeight,
                          );
                          return GestureDetector(
                            behavior: HitTestBehavior.opaque,
                            onTapUp: (d) => _handleBoardTap(d, size),
                            child: AnimatedBuilder(
                              animation: Listenable.merge([_moveAnim, _pulseAnim]),
                              builder: (_, _) => CustomPaint(
                                size: size,
                                painter: BoardPainter(
                                  machine: m,
                                  theme: t,
                                  moveProgress: _moveAnim.value,
                                  pulsePhase: _pulseAnim.value,
                                  activeHint: gm.activeHint,
                                  bursts: gm.bursts,
                                  colorBlindSymbols:
                                      gm.saveManager.data.colorBlindSymbols,
                                  reducedAnimations:
                                      gm.saveManager.data.reducedAnimations,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    ),

                    const SizedBox(height: 10),

                    // DESTINATION CONTAINERS
                    ContainerRowWidget(
                      containers: m.containers,
                      theme: t,
                      colorBlindSymbols: gm.saveManager.data.colorBlindSymbols,
                      pulseContainerId: gm.pulseContainerId,
                    ),

                    const SizedBox(height: 12),

                    // BOTTOM UTILITY BAR (Undo, Limited Hint, Restart)
                    Row(
                      children: [
                        Expanded(
                          child: _utilityBtn(
                            icon: Icons.undo_rounded,
                            label: 'Undo',
                            t: t,
                            onTap: gm.canUndo ? gm.undo : null,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _utilityBtn(
                            icon: Icons.lightbulb_rounded,
                            label: 'Hint',
                            badge: '${gm.hintsRemaining}',
                            accent: ThemeManager.yellow,
                            t: t,
                            onTap: () {
                              final used = gm.useHint();
                              if (!used) {
                                ShopSheet.show(context, gm);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _utilityBtn(
                            icon: Icons.refresh_rounded,
                            label: 'Restart',
                            t: t,
                            onTap: gm.restartLevel,
                          ),
                        ),
                        if (gm.flowSpeed == FlowSpeed.step) ...[
                          const SizedBox(width: 8),
                          Expanded(
                            child: _utilityBtn(
                              icon: Icons.skip_next_rounded,
                              label: 'Step',
                              accent: ThemeManager.purple,
                              t: t,
                              onTap: gm.stepOnce,
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),

            if (gm.phase == GamePhase.failed)
              Material(
                color: Colors.black.withValues(alpha: 0.42),
                child: Center(
                  child: Container(
                    width: 290,
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(28),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.error_rounded,
                            size: 46, color: ThemeManager.coral),
                        const SizedBox(height: 10),
                        Text(
                          'Level Failed!',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w900,
                            color: t.primaryText,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          gm.failReason ?? 'Try a different route!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 13.5,
                            color: t.secondaryText,
                          ),
                        ),
                        const SizedBox(height: 18),
                        if (gm.canUndo) ...[
                          BounceButton(
                            onTap: gm.undo,
                            child: Container(
                              width: double.infinity,
                              padding: const EdgeInsets.symmetric(vertical: 13),
                              decoration: BoxDecoration(
                                color: t.primaryButton,
                                borderRadius: BorderRadius.circular(18),
                              ),
                              child: const Center(
                                child: Text(
                                  'UNDO LAST MOVE',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(height: 10),
                        ],
                        Row(
                          children: [
                            Expanded(
                              child: BounceButton(
                                onTap: gm.restartLevel,
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 13),
                                  decoration: BoxDecoration(
                                    color: t.backgroundAccent,
                                    borderRadius: BorderRadius.circular(18),
                                  ),
                                  child: Center(
                                    child: Text(
                                      'Retry',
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
                                onTap: () {
                                  gm.exitToMenu();
                                  Navigator.of(context).pop();
                                },
                                child: Container(
                                  padding:
                                      const EdgeInsets.symmetric(vertical: 13),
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
              ),

            if (gm.phase == GamePhase.paused)
              PauseOverlay(
                theme: t,
                onResume: gm.resume,
                onRestart: () {
                  gm.resume();
                  gm.restartLevel();
                },
                onSettings: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => SettingsScreen(gameManager: gm),
                    ),
                  );
                },
                onHome: () {
                  gm.exitToMenu();
                  Navigator.of(context).pop();
                },
              ),

            if (gm.phase == GamePhase.victory)
              VictoryOverlay(
                theme: t,
                levelId: level.id,
                isDaily: level.isDaily,
                starsEarned: gm.lastStarsEarned,
                movesUsed: m.moves,
                targetMoves: level.targetMoves,
                bestMoves: level.isDaily
                    ? null
                    : gm.saveManager.data.bestMovesForLevel(level.id),
                bonusHintAwarded: gm.lastLevelAwardedHint,
                hasNextLevel: hasNext,
                reducedAnimations: gm.saveManager.data.reducedAnimations,
                onNext: () => gm.startLevel(level.id + 1),
                onReplay: gm.restartLevel,
                onHome: () {
                  gm.exitToMenu();
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ),
    );
  }

  Widget _iconBtn(IconData icon, AppThemeData t, VoidCallback onTap) {
    return BounceButton(
      onTap: onTap,
      child: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: t.containerBorder),
        ),
        child: Icon(icon, color: t.primaryText),
      ),
    );
  }

  Widget _hudStat(String label, String value, AppThemeData t, {Color? accent}) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w700,
            letterSpacing: 0.6,
            color: t.secondaryText,
          ),
        ),
        const SizedBox(height: 1),
        Text(
          value,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w800,
            color: accent ?? t.primaryText,
          ),
        ),
      ],
    );
  }

  Widget _utilityBtn({
    required IconData icon,
    required String label,
    required AppThemeData t,
    String? badge,
    Color? accent,
    VoidCallback? onTap,
  }) {
    return BounceButton(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: t.containerBorder),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 20, color: accent ?? t.primaryText),
            const SizedBox(width: 6),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.5,
                fontWeight: FontWeight.w700,
                color: t.primaryText,
              ),
            ),
            if (badge != null) ...[
              const SizedBox(width: 5),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: ThemeManager.yellow.withValues(alpha: 0.25),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  badge,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: t.primaryText,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
