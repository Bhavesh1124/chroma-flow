import 'package:flutter/material.dart';

import '../../core/game_manager.dart';
import '../../services/theme_manager.dart';
import '../widgets/bounce_button.dart';
import 'gameplay_screen.dart';

class LevelSelectScreen extends StatelessWidget {
  final GameManager gameManager;

  const LevelSelectScreen({super.key, required this.gameManager});

  @override
  Widget build(BuildContext context) {
    final t = gameManager.theme;
    final levels = gameManager.levelManager.levels;
    final unlockedUpTo = gameManager.saveManager.data.highestUnlockedLevel;

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              child: Row(
                children: [
                  BounceButton(
                    onTap: () {
                      gameManager.audioManager.playTap();
                      Navigator.of(context).pop();
                    },
                    child: Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: t.surface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: t.containerBorder),
                      ),
                      child: Icon(Icons.arrow_back_rounded, color: t.primaryText),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      'Select Level',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: t.primaryText,
                      ),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: t.containerBorder),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.star_rounded,
                            size: 18, color: ThemeManager.yellow),
                        const SizedBox(width: 4),
                        Text(
                          '${gameManager.totalStars}/${levels.length * 3}',
                          style: TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: t.primaryText,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: GridView.builder(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: 0.92,
                ),
                itemCount: levels.length,
                itemBuilder: (context, index) {
                  final level = levels[index];
                  final unlocked = level.id <= unlockedUpTo;
                  final stars =
                      gameManager.saveManager.data.starsForLevel(level.id);
                  final isMilestone = level.id % 5 == 0;

                  return BounceButton(
                    onTap: unlocked
                        ? () {
                            gameManager.audioManager.playTap();
                            gameManager.startLevel(level.id);
                            Navigator.of(context).pushReplacement(
                              MaterialPageRoute(
                                builder: (_) =>
                                    GameplayScreen(gameManager: gameManager),
                              ),
                            );
                          }
                        : null,
                    child: Container(
                      decoration: BoxDecoration(
                        color: unlocked ? t.surface : t.trackBase,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: isMilestone && unlocked
                              ? ThemeManager.mint
                              : t.containerBorder,
                          width: isMilestone && unlocked ? 2 : 1.4,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          if (!unlocked)
                            Icon(Icons.lock_rounded,
                                size: 22, color: t.secondaryText)
                          else ...[
                            Text(
                              '${level.id}',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w900,
                                color: t.primaryText,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: List.generate(3, (s) {
                                return Icon(
                                  Icons.star_rounded,
                                  size: 13,
                                  color: s < stars
                                      ? ThemeManager.yellow
                                      : t.trackRail,
                                );
                              }),
                            ),
                            if (isMilestone) ...[
                              const SizedBox(height: 2),
                              const Icon(
                                Icons.lightbulb_rounded,
                                size: 11,
                                color: ThemeManager.mint,
                              ),
                            ],
                          ],
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
