import 'dart:io';

import 'package:chroma_flow/core/daily_puzzle.dart';
import 'package:chroma_flow/core/hint_solver.dart';
import 'package:chroma_flow/core/level_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('All 30 levels load cleanly and are mathematically solvable', () {
    final raw = File('assets/levels/levels.json').readAsStringSync();
    final manager = LevelManager()..loadFromJsonString(raw);
    expect(manager.totalLevels, greaterThanOrEqualTo(30));

    final unsolvable = <int>[];
    for (final level in manager.levels) {
      final result = HintSolver.solve(level, maxVisited: 12000, maxDepth: 22);
      if (!result.solvable) {
        unsolvable.add(level.id);
        // ignore: avoid_print
        print('FAIL Level ${level.id} (${level.title}): visited=${result.visitedStates}');
      } else {
        // ignore: avoid_print
        print('OK   Level ${level.id.toString().padLeft(2)} (${level.title.padRight(15)}): minMoves=${result.minMoves}, target=${level.targetMoves}, visited=${result.visitedStates}');
      }
    }

    expect(unsolvable, isEmpty, reason: 'Unsolvable levels: $unsolvable');
  });

  test('Daily puzzle generated from date seed is solvable and deterministic', () {
    final raw = File('assets/levels/levels.json').readAsStringSync();
    final manager = LevelManager()..loadFromJsonString(raw);
    final date = DateTime(2026, 12, 26);

    final p1 = DailyPuzzleGenerator.generateForDate(date, manager.levels);
    final p2 = DailyPuzzleGenerator.generateForDate(date, manager.levels);
    expect(p1.title, equals(p2.title));
    expect(p1.id, equals(p2.id));

    final res = HintSolver.solve(p1, maxVisited: 12000, maxDepth: 22);
    expect(res.solvable, isTrue, reason: 'Daily puzzle for ${p1.dailyDateKey} was unsolvable');
  });
}
