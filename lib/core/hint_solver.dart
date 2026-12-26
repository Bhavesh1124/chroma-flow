import 'dart:collection';

import 'models/enums.dart';
import 'models/game_snapshot.dart';
import 'models/level_data.dart';
import 'sorting_machine.dart';

enum HintActionType {
  rotateSwitch,
  releaseBuffer,
}

class HintAction {
  final HintActionType type;
  final int switchX;
  final int switchY;
  final Direction recommendedDir;
  final int estimatedMovesToWin;

  const HintAction({
    this.type = HintActionType.rotateSwitch,
    required this.switchX,
    required this.switchY,
    required this.recommendedDir,
    required this.estimatedMovesToWin,
  });

  String get coordKey => '$switchX,$switchY';
}

class SolveResult {
  final bool solvable;
  final int minMoves;
  final List<HintAction> solution;
  final int visitedStates;

  const SolveResult({
    required this.solvable,
    required this.minMoves,
    required this.solution,
    required this.visitedStates,
  });
}

class _SearchNode {
  final GameSnapshot snapshot;
  final List<HintAction> path;

  const _SearchNode(this.snapshot, this.path);
}

class HintSolver {
  static String _stateKey(SortingMachine machine) {
    final buf = StringBuffer();
    final switchKeys = machine.conveyor.switchDirs.keys.toList()..sort();
    for (final k in switchKeys) {
      buf.write('$k:${machine.conveyor.switchDirs[k]!.index};');
    }
    buf.write('|');
    final sortedBalls = machine.balls.toList()
      ..sort((a, b) => a.id.compareTo(b.id));
    for (final b in sortedBalls) {
      buf.write(
        '${b.id}:${b.color.index}:${b.sorted ? 'S' : '${b.x},${b.y}'}${b.isFrozen ? 'F' : ''};',
      );
    }
    buf.write('|');
    for (final c in machine.containers) {
      buf.write('${c.id}:${c.filledBalls.length}${c.isLocked ? 'L' : ''};');
    }
    buf.write('|B:${(machine.conveyor.brokenTiles.toList()..sort()).join(",")}');
    buf.write('|K:${(machine.collectedKeys.toList()..sort()).join(",")}');
    return buf.toString();
  }

  /// Finds the shortest sequence of switch taps and buffer-bay releases
  /// to solve [level] from its initial state or from [fromSnapshot].
  static SolveResult solve(
    LevelData level, {
    GameSnapshot? fromSnapshot,
    int maxVisited = 10000,
    int maxDepth = 24,
  }) {
    final initialMachine = SortingMachine(level);
    if (fromSnapshot != null) {
      initialMachine.restoreSnapshot(fromSnapshot);
    }
    initialMachine.settle();
    if (initialMachine.isWon) {
      return const SolveResult(
        solvable: true,
        minMoves: 0,
        solution: [],
        visitedStates: 1,
      );
    }

    final startSnap = initialMachine.takeSnapshot();
    final queue = Queue<_SearchNode>();
    final visited = <String>{_stateKey(initialMachine)};
    queue.add(_SearchNode(startSnap, const []));

    while (queue.isNotEmpty && visited.length < maxVisited) {
      final current = queue.removeFirst();
      if (current.path.length >= maxDepth) continue;

      final baseMachine = SortingMachine(level);
      baseMachine.restoreSnapshot(current.snapshot);

      // Action 1: Rotate any switch tile
      for (final sw in baseMachine.conveyor.switchCells) {
        final validDirs = baseMachine.conveyor.validDirsForSwitch(sw);
        if (validDirs.length <= 1) continue;

        final testMachine = SortingMachine(level);
        testMachine.restoreSnapshot(current.snapshot);
        if (!testMachine.tapSwitch(sw.x, sw.y)) continue;

        final newDir = testMachine.conveyor.directionAt(sw.x, sw.y)!;
        testMachine.settle();

        final nextAction = HintAction(
          type: HintActionType.rotateSwitch,
          switchX: sw.x,
          switchY: sw.y,
          recommendedDir: newDir,
          estimatedMovesToWin: current.path.length + 1,
        );
        final newPath = [...current.path, nextAction];

        if (testMachine.isWon) {
          return SolveResult(
            solvable: true,
            minMoves: newPath.length,
            solution: newPath,
            visitedStates: visited.length,
          );
        }

        final key = _stateKey(testMachine);
        if (visited.add(key)) {
          queue.add(_SearchNode(testMachine.takeSnapshot(), newPath));
        }
      }

      // Action 2: Release any occupied Buffer Bay
      for (final bufCell in baseMachine.conveyor.bufferCells) {
        if (baseMachine.ballAt(bufCell.x, bufCell.y) == null) continue;

        final testMachine = SortingMachine(level);
        testMachine.restoreSnapshot(current.snapshot);
        if (!testMachine.tapBuffer(bufCell.x, bufCell.y)) continue;

        testMachine.settle();

        final nextAction = HintAction(
          type: HintActionType.releaseBuffer,
          switchX: bufCell.x,
          switchY: bufCell.y,
          recommendedDir: bufCell.dir,
          estimatedMovesToWin: current.path.length + 1,
        );
        final newPath = [...current.path, nextAction];

        if (testMachine.isWon) {
          return SolveResult(
            solvable: true,
            minMoves: newPath.length,
            solution: newPath,
            visitedStates: visited.length,
          );
        }

        final key = _stateKey(testMachine);
        if (visited.add(key)) {
          queue.add(_SearchNode(testMachine.takeSnapshot(), newPath));
        }
      }
    }

    return SolveResult(
      solvable: false,
      minMoves: -1,
      solution: const [],
      visitedStates: visited.length,
    );
  }

  /// Returns the single best next action (switch tap or buffer release).
  static HintAction? nextHint(SortingMachine machine) {
    final result = solve(
      machine.level,
      fromSnapshot: machine.takeSnapshot(),
      maxVisited: 5000,
      maxDepth: 18,
    );
    if (!result.solvable || result.solution.isEmpty) return null;
    final first = result.solution.first;
    return HintAction(
      type: first.type,
      switchX: first.switchX,
      switchY: first.switchY,
      recommendedDir: first.recommendedDir,
      estimatedMovesToWin: result.minMoves,
    );
  }
}
