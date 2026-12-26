import 'dart:io';

import 'package:chroma_flow/core/game_manager.dart';
import 'package:chroma_flow/core/level_manager.dart';
import 'package:chroma_flow/core/models/enums.dart';
import 'package:chroma_flow/core/sorting_machine.dart';
import 'package:chroma_flow/services/audio_manager.dart';
import 'package:chroma_flow/services/monetization_config.dart';
import 'package:chroma_flow/services/save_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late LevelManager levelManager;

  setUp(() {
    final raw = File('assets/levels/levels.json').readAsStringSync();
    levelManager = LevelManager()..loadFromJsonString(raw);
  });

  test('Switch tap rotates direction, counts move, and Undo restores exact state', () {
    final l1 = levelManager.getLevelById(1)!;
    final m = SortingMachine(l1);
    final before = m.takeSnapshot();

    expect(m.moves, 0);
    expect(m.conveyor.directionAt(2, 2), Direction.right);

    final rotated = m.tapSwitch(2, 2);
    expect(rotated, isTrue);
    expect(m.moves, 1);
    expect(m.conveyor.directionAt(2, 2), Direction.left);

    m.settle();
    expect(m.sortedCount, 1);

    m.restoreSnapshot(before);
    expect(m.moves, 0);
    expect(m.sortedCount, 0);
    expect(m.conveyor.directionAt(2, 2), Direction.right);
  });

  test('Locked container unlocks after prerequisite container fills (Level 16)', () {
    final l16 = levelManager.getLevelById(16)!;
    final m = SortingMachine(l16);
    m.settle();
    expect(m.containers[1].isLocked, isTrue);

    m.tapSwitch(2, 2); // rotate to left (Blue)
    m.settle();
    expect(m.containers[0].isFull, isTrue);
    expect(m.containers[1].isLocked, isFalse);

    m.tapSwitch(2, 2); // rotate to right (Yellow)
    m.settle();
    expect(m.isWon, isTrue);
  });

  test('Frozen ball thaws after prerequisite container fills (Level 23)', () {
    final l23 = levelManager.getLevelById(23)!;
    final m = SortingMachine(l23);
    expect(m.balls[1].isFrozen, isTrue);

    m.tapSwitch(2, 2); // Blue left
    m.settle();
    expect(m.balls[1].isFrozen, isFalse);

    m.tapSwitch(2, 2); // Purple right
    m.settle();
    expect(m.isWon, isTrue);
  });

  test('Rainbow ball fits any unlocked container (Level 21)', () {
    final l21 = levelManager.getLevelById(21)!;
    final m = SortingMachine(l21);
    m.tapSwitch(2, 2); // Coral left
    m.settle();
    expect(m.containers[0].isFull, isTrue);
    expect(m.isWon, isFalse);

    m.tapSwitch(2, 2); // Rainbow right into Mint
    m.settle();
    expect(m.isWon, isTrue);
  });

  test('SaveManager persists progress offline and never lowers best stars', () async {
    final tmpDir = await Directory.systemTemp.createTemp('chroma_save_test_');
    try {
      final sm = SaveManager(overrideDirectory: tmpDir.path);
      final awarded = sm.recordLevelCompletion(
        levelId: 5,
        starsEarned: 3,
        movesUsed: 5,
        maxLevels: 30,
        isDaily: false,
      );
      expect(awarded, isTrue); // Level 5 milestone awards +1 hint
      expect(sm.data.hintsRemaining, MonetizationConfig.starterHints + 1);
      expect(sm.data.highestUnlockedLevel, 6);

      // Replaying with fewer stars must NOT reduce earned stars
      sm.recordLevelCompletion(
        levelId: 5,
        starsEarned: 1,
        movesUsed: 12,
        maxLevels: 30,
        isDaily: false,
      );
      expect(sm.data.starsForLevel(5), 3);
      expect(sm.data.bestMovesForLevel(5), 5);
      await sm.save();

      final sm2 = SaveManager(overrideDirectory: tmpDir.path);
      await sm2.load();
      expect(sm2.data.starsForLevel(5), 3);
      expect(sm2.data.highestUnlockedLevel, 6);
      expect(sm2.data.hintsRemaining, MonetizationConfig.starterHints + 1);
    } finally {
      await tmpDir.delete(recursive: true);
    }
  });

  test('Limited hints decrement properly and respect daily rewarded-ad cap', () async {
    final tmpDir = await Directory.systemTemp.createTemp('chroma_hint_test_');
    try {
      final sm = SaveManager(overrideDirectory: tmpDir.path);
      final gm = GameManager(
        levelManager: levelManager,
        saveManager: sm,
        audioManager: AudioManager(),
      );
      gm.startLevel(1);

      expect(gm.hintsRemaining, MonetizationConfig.starterHints);
      expect(gm.useHint(), isTrue);
      expect(gm.hintsRemaining, MonetizationConfig.starterHints - 1);
      expect(gm.activeHint, isNotNull);

      // Drain remaining hints
      sm.data.hintsRemaining = 0;
      expect(gm.useHint(), isFalse);

      // Claim rewarded ad hints up to daily cap
      for (int i = 0; i < MonetizationConfig.dailyRewardedHintCap; i++) {
        final res = await gm.claimRewardedAdHint();
        expect(res.success, isTrue);
      }
      final overCap = await gm.claimRewardedAdHint();
      expect(overCap.success, isFalse);
      gm.dispose();
    } finally {
      await tmpDir.delete(recursive: true);
    }
  });
}
