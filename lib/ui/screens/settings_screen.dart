import 'package:flutter/material.dart';

import '../../core/game_manager.dart';
import '../../services/theme_manager.dart';
import '../widgets/bounce_button.dart';
import 'themes_screen.dart';

class SettingsScreen extends StatelessWidget {
  final GameManager gameManager;

  const SettingsScreen({super.key, required this.gameManager});

  Future<void> _confirmReset(BuildContext context) async {
    final t = gameManager.theme;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: t.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(
          'Reset Progress?',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: t.primaryText,
          ),
        ),
        content: Text(
          'This will clear all unlocked levels, stars, best scores, and daily puzzle badges on this device. Settings and purchased entitlements are kept.',
          style: TextStyle(color: t.secondaryText, fontSize: 13.5),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Cancel', style: TextStyle(color: t.secondaryText)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: ThemeManager.coral,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Reset'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      gameManager.resetAllProgress();
    }
  }

  @override
  Widget build(BuildContext context) {
    final gm = gameManager;
    final s = gm.saveManager.data;
    final t = gm.theme;

    return Scaffold(
      backgroundColor: t.background,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          children: [
            Row(
              children: [
                BounceButton(
                  onTap: () {
                    gm.audioManager.playTap();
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
                  'Settings',
                  style: TextStyle(
                    fontSize: 22,
                    fontWeight: FontWeight.w800,
                    color: t.primaryText,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 18),
            _toggleCard(
              icon: Icons.volume_up_rounded,
              title: 'Sound Effects',
              subtitle: 'Taps, chimes, switch clicks',
              value: s.sfxEnabled,
              t: t,
              onChanged: (v) => gm.updateSettings(sfx: v),
            ),
            _toggleCard(
              icon: Icons.music_note_rounded,
              title: 'Background Music',
              subtitle: 'Calm offline ambient loop',
              value: s.musicEnabled,
              t: t,
              onChanged: (v) => gm.updateSettings(music: v),
            ),
            _toggleCard(
              icon: Icons.vibration_rounded,
              title: 'Vibration',
              subtitle: 'Gentle haptic feedback',
              value: s.vibrationEnabled,
              t: t,
              onChanged: (v) => gm.updateSettings(vibration: v),
            ),
            _toggleCard(
              icon: Icons.motion_photos_off_rounded,
              title: 'Reduced Animations',
              subtitle: 'Simpler transitions and confetti off',
              value: s.reducedAnimations,
              t: t,
              onChanged: (v) => gm.updateSettings(reducedAnimations: v),
            ),
            _toggleCard(
              icon: Icons.accessibility_new_rounded,
              title: 'Color Accessibility',
              subtitle: 'Show geometric symbols on balls & bins',
              value: s.colorBlindSymbols,
              t: t,
              onChanged: (v) => gm.updateSettings(colorBlindSymbols: v),
            ),
            const SizedBox(height: 8),
            BounceButton(
              onTap: () {
                gm.audioManager.playTap();
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (_) => ThemesScreen(gameManager: gm),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: t.containerBorder),
                ),
                child: Row(
                  children: [
                    Icon(Icons.palette_rounded, color: ThemeManager.purple),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Theme',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: t.primaryText,
                            ),
                          ),
                          Text(
                            t.name,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: t.secondaryText,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: t.secondaryText),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            BounceButton(
              onTap: () => _confirmReset(context),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 15),
                decoration: BoxDecoration(
                  color: ThemeManager.coral.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                      color: ThemeManager.coral.withValues(alpha: 0.45)),
                ),
                child: const Center(
                  child: Text(
                    'Reset Game Progress',
                    style: TextStyle(
                      fontSize: 14.5,
                      fontWeight: FontWeight.w800,
                      color: ThemeManager.coral,
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'CHROMA FLOW v1.0.0 · 100% Offline Ready',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11.5, color: t.secondaryText),
            ),
          ],
        ),
      ),
    );
  }

  Widget _toggleCard({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool value,
    required AppThemeData t,
    required ValueChanged<bool> onChanged,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: t.containerBorder),
      ),
      child: Row(
        children: [
          Icon(icon, color: t.primaryButton, size: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: t.primaryText,
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(fontSize: 12, color: t.secondaryText),
                ),
              ],
            ),
          ),
          Switch(
            value: value,
            activeTrackColor: ThemeManager.mint,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}
