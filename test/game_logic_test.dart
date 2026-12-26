import 'dart:io';

import 'package:chroma_flow/core/game_manager.dart';
import 'package:chroma_flow/core/hint_solver.dart';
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

  test('Buffer Bay parks blocking balls and releases on tap (Level 6)', () {
    final l6 = levelManager.getLevelById(6)!;
    final m = SortingMachine(l6);
    final res = HintSolver.solve(l6);
    expect(res.solvable, isTrue);
    expect(res.solution.any((a) => a.type == HintActionType.releaseBuffer), isTrue);

    // Replay BFS solution step-by-step
    for (final act in res.solution) {
      if (act.type == HintActionType.releaseBuffer) {
        expect(m.tapBuffer(act.switchX, act.switchY), isTrue);
      } else {
        expect(m.tapSwitch(act.switchX, act.switchY), isTrue);
      }
      m.settle();
    }
    expect(m.isWon, isTrue);
  });

  test('Paint Gate transforms ball colors before sorting (Level 11)', () {
    final l11 = levelManager.getLevelById(11)!;
    final m = SortingMachine(l11);
    expect(m.balls.every((b) => b.color == BallColor.coral), isTrue);

    final res = HintSolver.solve(l11);
    expect(res.solvable, isTrue);
    m.settle();
    for (final act in res.solution) {
      if (act.type == HintActionType.releaseBuffer) {
        m.tapBuffer(act.switchX, act.switchY);
      } else {
        m.tapSwitch(act.switchX, act.switchY);
      }
      m.settle();
    }
    expect(m.isWon, isTrue);
  });

  test('Teleporter Portal warps balls across board (Level 16)', () {
    final l16 = levelManager.getLevelById(16)!;
    final m = SortingMachine(l16);
    final res = HintSolver.solve(l16);
    expect(res.solvable, isTrue);
    m.settle();

    bool sawTeleport = false;
    for (final act in res.solution) {
      if (act.type == HintActionType.releaseBuffer) {
        m.tapBuffer(act.switchX, act.switchY);
      } else {
        m.tapSwitch(act.switchX, act.switchY);
      }
      final events = m.settle();
      if (events.any((e) => e.type == SimulationEventType.ballTeleported)) {
        sawTeleport = true;
      }
    }
    expect(sawTeleport, isTrue);
    expect(m.isWon, isTrue);
  });

  test('Grand Master Level 30 solves cleanly with all combined mechanics', () {
    final l30 = levelManager.getLevelById(30)!;
    final m = SortingMachine(l30);
    final res = HintSolver.solve(l30, maxVisited: 12000, maxDepth: 24);
    expect(res.solvable, isTrue);
    m.settle();
    for (final act in res.solution) {
      if (act.type == HintActionType.releaseBuffer) {
        m.tapBuffer(act.switchX, act.switchY);
      } else {
        m.tapSwitch(act.switchX, act.switchY);
      }
      m.settle();
    }
    expect(m.isWon, isTrue);
  });

  test('SaveManager persists progress offline and never lowers best stars', () async {
    final tmpDir = await Directory.systemTemp.createTemp('chroma_save_test_');
    try {
      final sm = SaveManager(overrideDirectory: tmpDir.path);
      final awarded = sm.recordLevelCompletion(
        levelId: 5,
        starsEarned: 3,
        movesUsed: 4,
        maxLevels: 30,
        isDaily: false,
      );
      expect(awarded, isTrue);
      expect(sm.data.hintsRemaining, MonetizationConfig.starterHints + 1);
      expect(sm.data.highestUnlockedLevel, 6);

      sm.recordLevelCompletion(
        levelId: 5,
        starsEarned: 1,
        movesUsed: 12,
        maxLevels: 30,
        isDaily: false,
      );
      expect(sm.data.starsForLevel(5), 3);
      expect(sm.data.bestMovesForLevel(5), 4);
      await sm.save();

      final sm2 = SaveManager(overrideDirectory: tmpDir.path);
      await sm2.load();
      expect(sm2.data.starsForLevel(5), 3);
      expect(sm2.data.highestUnlockedLevel, 6);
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

      sm.data.hintsRemaining = 0;
      expect(gm.useHint(), isFalse);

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
