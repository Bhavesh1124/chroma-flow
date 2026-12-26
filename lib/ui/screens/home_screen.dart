import 'package:flutter/material.dart';

import '../../core/daily_puzzle.dart';
import '../../core/game_manager.dart';
import '../../services/theme_manager.dart';
import '../widgets/bounce_button.dart';
import '../widgets/mini_machine_widget.dart';
import 'gameplay_screen.dart';
import 'level_select_screen.dart';
import 'settings_screen.dart';
import 'shop_sheet.dart';
import 'themes_screen.dart';

class HomeScreen extends StatefulWidget {
  final GameManager gameManager;

  const HomeScreen({super.key, required this.gameManager});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _breathCtrl;

  @override
  void initState() {
    super.initState();
    _breathCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _breathCtrl.dispose();
    super.dispose();
  }

  void _openGameplay() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => GameplayScreen(gameManager: widget.gameManager),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final gm = widget.gameManager;
    final t = gm.theme;
    final todayKey = DailyPuzzleGenerator.formatDateKey(DateTime.now());
    final dailyDone = gm.saveManager.data.isDailyCompleted(todayKey);

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 14),
          child: Column(
            children: [
              // TOP: Stars pill, Hints pill, Settings button
              Row(
                children: [
                  _chip(
                    icon: Icons.star_rounded,
                    iconColor: ThemeManager.yellow,
                    label: '${gm.totalStars}',
                    t: t,
                  ),
                  const SizedBox(width: 8),
                  BounceButton(
                    onTap: () {
                      gm.audioManager.playTap();
                      ShopSheet.show(context, gm);
                    },
                    child: _chip(
                      icon: Icons.lightbulb_rounded,
                      iconColor: ThemeManager.mint,
                      label: '${gm.hintsRemaining}',
                      t: t,
                    ),
                  ),
                  const Spacer(),
                  BounceButton(
                    onTap: () {
                      gm.audioManager.playTap();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => SettingsScreen(gameManager: gm),
                        ),
                      );
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.containerBorder),
                      ),
                      child: Icon(Icons.settings_rounded, color: t.primaryText),
                    ),
                  ),
                ],
              ),

              const Spacer(flex: 2),

              // LOGO
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _logoDot(ThemeManager.coral),
                  _logoDot(ThemeManager.yellow),
                  _logoDot(ThemeManager.blue),
                  _logoDot(ThemeManager.mint),
                  _logoDot(ThemeManager.purple),
                ],
              ),
              const SizedBox(height: 10),
              Text(
                'CHROMA FLOW',
                style: TextStyle(
                  fontSize: 32,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 1.8,
                  color: t.primaryText,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                'Sort the Colors. Find the Flow.',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w500,
                  color: t.secondaryText,
                ),
              ),

              const Spacer(flex: 2),

              // CENTER: Animated miniature sorting machine
              MiniMachineWidget(
                theme: t,
                reducedAnimations: gm.saveManager.data.reducedAnimations,
              ),

              const Spacer(flex: 2),

              // Current level indicator + Challenge Mode selector
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    gm.hasResumableLevel
                        ? 'Lv ${gm.saveManager.data.activeSnapshot!.isDaily ? 'Daily' : gm.saveManager.data.activeSnapshot!.levelId} in progress'
                        : 'Level ${gm.saveManager.data.highestUnlockedLevel}/${gm.levelManager.totalLevels}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: t.secondaryText,
                    ),
                  ),
                  const SizedBox(width: 10),
                  BounceButton(
                    onTap: gm.cycleChallengeMode,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: (gm.challengeMode.name == 'expert'
                                ? ThemeManager.coral
                                : gm.challengeMode.name == 'hard'
                                    ? ThemeManager.yellow
                                    : ThemeManager.mint)
                            .withValues(alpha: 0.22),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: gm.challengeMode.name == 'expert'
                              ? ThemeManager.coral
                              : gm.challengeMode.name == 'hard'
                                  ? ThemeManager.yellow
                                  : ThemeManager.mint,
                          width: 1.2,
                        ),
                      ),
                      child: Text(
                        '${gm.challengeMode.label} ▾',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w900,
                          color: t.primaryText,
                          letterSpacing: 0.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),

              // MAIN ACTION: Large breathing PLAY button
              AnimatedBuilder(
                animation: _breathCtrl,
                builder: (context, child) {
                  final scale = gm.saveManager.data.reducedAnimations
                      ? 1.0
                      : 1.0 + 0.032 * _breathCtrl.value;
                  return Transform.scale(scale: scale, child: child);
                },
                child: BounceButton(
                  onTap: () {
                    gm.audioManager.playTap();
                    if (gm.hasResumableLevel) {
                      gm.resumeSavedLevel();
                    } else {
                      gm.startLevel(gm.saveManager.data.highestUnlockedLevel);
                    }
                    _openGameplay();
                  },
                  child: Container(
                    width: 230,
                    padding: const EdgeInsets.symmetric(vertical: 18),
                    decoration: BoxDecoration(
                      color: t.primaryButton,
                      borderRadius: BorderRadius.circular(28),
                      boxShadow: [
                        BoxShadow(
                          color: t.primaryButton.withValues(alpha: 0.35),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.play_arrow_rounded, color: Colors.white, size: 28),
                        const SizedBox(width: 6),
                        Text(
                          gm.hasResumableLevel ? 'CONTINUE' : 'PLAY',
                          style: const TextStyle(
                            fontSize: 19,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1.1,
                            color: Colors.white,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),

              const Spacer(flex: 2),

              // BOTTOM: Daily, Levels, Themes, Shop
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _bottomTile(
                    icon: dailyDone
                        ? Icons.verified_rounded
                        : Icons.calendar_today_rounded,
                    label: dailyDone ? 'Done' : 'Daily',
                    accent: ThemeManager.coral,
                    t: t,
                    onTap: () {
                      gm.audioManager.playTap();
                      gm.startDailyPuzzle();
                      _openGameplay();
                    },
                  ),
                  _bottomTile(
                    icon: Icons.grid_view_rounded,
                    label: 'Levels',
                    accent: ThemeManager.blue,
                    t: t,
                    onTap: () {
                      gm.audioManager.playTap();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => LevelSelectScreen(gameManager: gm),
                        ),
                      );
                    },
                  ),
                  _bottomTile(
                    icon: Icons.palette_rounded,
                    label: 'Themes',
                    accent: ThemeManager.purple,
                    t: t,
                    onTap: () {
                      gm.audioManager.playTap();
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => ThemesScreen(gameManager: gm),
                        ),
                      );
                    },
                  ),
                  _bottomTile(
                    icon: Icons.storefront_rounded,
                    label: 'Hints',
                    accent: ThemeManager.mint,
                    t: t,
                    onTap: () {
                      gm.audioManager.playTap();
                      ShopSheet.show(context, gm);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 6),
            ],
          ),
        ),
      ),
    );
  }

  Widget _logoDot(Color color) {
    return Container(
      width: 11,
      height: 11,
      margin: const EdgeInsets.symmetric(horizontal: 3.5),
      decoration: BoxDecoration(color: color, shape: BoxShape.circle),
    );
  }

  Widget _chip({
    required IconData icon,
    required Color iconColor,
    required String label,
    required AppThemeData t,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: t.containerBorder),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 18, color: iconColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: t.primaryText,
            ),
          ),
        ],
      ),
    );
  }

  Widget _bottomTile({
    required IconData icon,
    required String label,
    required Color accent,
    required AppThemeData t,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: BounceButton(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              color: t.surface,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: t.containerBorder),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, size: 22, color: accent),
                const SizedBox(height: 5),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: t.primaryText,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
