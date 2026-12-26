import 'package:flutter/material.dart';

import '../../core/game_manager.dart';
import '../../services/theme_manager.dart';
import '../widgets/bounce_button.dart';
import 'shop_sheet.dart';

class ThemesScreen extends StatelessWidget {
  final GameManager gameManager;

  const ThemesScreen({super.key, required this.gameManager});

  @override
  Widget build(BuildContext context) {
    final t = gameManager.theme;

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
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
                  Text(
                    'Themes',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: t.primaryText,
                    ),
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      const Icon(Icons.star_rounded,
                          size: 18, color: ThemeManager.yellow),
                      const SizedBox(width: 4),
                      Text(
                        '${gameManager.totalStars}',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: t.primaryText,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 18),
              ...ThemeManager.allThemes.map((item) {
                final unlocked = gameManager.isThemeUnlocked(item);
                final selected = item.id == t.id;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 14),
                  child: BounceButton(
                    onTap: () {
                      if (unlocked) {
                        gameManager.selectTheme(item.id);
                      } else {
                        gameManager.audioManager.playTap();
                        ShopSheet.show(context, gameManager);
                      }
                    },
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: item.surface,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: selected ? item.primaryButton : item.containerBorder,
                          width: selected ? 3 : 1.5,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.05),
                            blurRadius: 10,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Row(
                        children: [
                          // Mini color preview card
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: item.background,
                              borderRadius: BorderRadius.circular(18),
                              border: Border.all(color: item.trackRail),
                            ),
                            child: Wrap(
                              alignment: WrapAlignment.center,
                              runAlignment: WrapAlignment.center,
                              spacing: 4,
                              runSpacing: 4,
                              children: item.ballColors.values
                                  .take(4)
                                  .map((c) => Container(
                                        width: 18,
                                        height: 18,
                                        decoration: BoxDecoration(
                                          color: c,
                                          shape: BoxShape.circle,
                                        ),
                                      ))
                                  .toList(),
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  item.name,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w800,
                                    color: item.primaryText,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  item.subtitle,
                                  style: TextStyle(
                                    fontSize: 12.5,
                                    color: item.secondaryText,
                                  ),
                                ),
                                if (!unlocked) ...[
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(Icons.star_rounded,
                                          size: 14, color: ThemeManager.yellow),
                                      const SizedBox(width: 3),
                                      Text(
                                        'Unlock at ${item.requiredStars} stars',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: item.secondaryText,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                          if (selected)
                            Icon(Icons.check_circle_rounded,
                                color: item.primaryButton, size: 28)
                          else if (!unlocked)
                            Icon(Icons.lock_rounded,
                                color: item.secondaryText, size: 24),
                        ],
                      ),
                    ),
                  ),
                );
              }),
            ],
          ),
        ),
      ),
    );
  }
}
