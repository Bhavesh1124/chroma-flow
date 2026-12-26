import 'conveyor_manager.dart';
import 'models/ball.dart';
import 'models/container_bin.dart';
import 'models/enums.dart';
import 'models/game_snapshot.dart';
import 'models/level_data.dart';

class SortingMachine {
  final LevelData level;
  late ConveyorManager conveyor;
  late List<Ball> balls;
  late List<ContainerBin> containers;
  int moves = 0;
  int mistakes = 0;
  int comboCount = 0;
  final Set<int> _reportedRejectIds = {};
  final Set<String> _releasedBuffers = {};
  final Set<String> collectedKeys = {};

  SortingMachine(this.level) {
    reset();
  }

  void reset() {
    conveyor = ConveyorManager(level);
    balls = level.initialBalls.map((b) => b.clone()).toList();
    containers = level.containers.map((c) => c.clone()).toList();
    moves = 0;
    mistakes = 0;
    comboCount = 0;
    _reportedRejectIds.clear();
    _releasedBuffers.clear();
    collectedKeys.clear();
  }

  GameSnapshot takeSnapshot() => GameSnapshot(
        levelId: level.id,
        isDaily: level.isDaily,
        dailyDateKey: level.dailyDateKey,
        balls: balls.map((b) => b.clone()).toList(),
        switchDirs: conveyor.snapshotSwitchDirs(),
        containers: containers.map((c) => c.clone()).toList(),
        moves: moves,
        mistakes: mistakes,
        brokenTiles: Set<String>.from(conveyor.brokenTiles),
        collectedKeys: Set<String>.from(collectedKeys),
      );

  void restoreSnapshot(GameSnapshot snap) {
    balls = snap.balls.map((b) => b.clone()).toList();
    containers = snap.containers.map((c) => c.clone()).toList();
    conveyor.restoreSwitchDirs(snap.switchDirs);
    conveyor.brokenTiles
      ..clear()
      ..addAll(snap.brokenTiles);
    collectedKeys
      ..clear()
      ..addAll(snap.collectedKeys);
    moves = snap.moves;
    mistakes = snap.mistakes;
    _reportedRejectIds.clear();
    _releasedBuffers.clear();
  }

  ContainerBin? containerById(String? id) {
    if (id == null) return null;
    for (final c in containers) {
      if (c.id == id) return c;
    }
    return null;
  }

  bool get isWon => balls.isNotEmpty && balls.every((b) => b.sorted);

  int get sortedCount => balls.where((b) => b.sorted).length;

  int get totalBalls => balls.length;

  double get progress => totalBalls == 0 ? 1.0 : sortedCount / totalBalls;

  Ball? ballAt(int x, int y) {
    for (final b in balls) {
      if (!b.sorted && b.x == x && b.y == y) return b;
    }
    return null;
  }

  bool tapSwitch(int x, int y, {bool countMove = true}) {
    final rotated = conveyor.rotateSwitch(x, y);
    if (rotated) {
      if (countMove) moves += 1;
      _reportedRejectIds.clear();
    }
    return rotated;
  }

  bool tapBuffer(int x, int y, {bool countMove = true}) {
    final cell = conveyor.cellAt(x, y);
    if (cell == null || cell.type != CellType.buffer) return false;
    final b = ballAt(x, y);
    if (b == null || b.isFrozen) return false;
    final next = conveyor.nextCell(x, y, ballColor: b.color);
    if (next == null) return false;
    if (ballAt(next.$1, next.$2) != null) return false;

    _releasedBuffers.add(cell.coordKey);
    if (countMove) moves += 1;
    _reportedRejectIds.clear();
    return true;
  }

  List<SimulationEvent> step() {
    final events = <SimulationEvent>[];

    for (final ball in balls) {
      ball.prevX = ball.x;
      ball.prevY = ball.y;
      ball.rejectPulse = false;
      ball.paintFlash = false;
      ball.teleportFlash = false;
    }

    if (isWon) return events;

    // 1. Exit checks
    for (final ball in balls) {
      if (ball.sorted) continue;
      final cell = conveyor.cellAt(ball.x, ball.y);
      if (cell != null && cell.type == CellType.exit) {
        _tryAcceptBall(ball, cell.containerId, events);
      }
    }

    if (isWon) {
      events.add(const SimulationEvent(type: SimulationEventType.levelWon));
      return events;
    }

    // 2. Movement loop
    final occupied = <String, int>{};
    for (final b in balls) {
      if (!b.sorted) {
        occupied[ConveyorManager.key(b.x, b.y)] = b.id;
      }
    }

    final movedIds = <int>{};
    bool progressed = true;
    while (progressed) {
      progressed = false;
      for (final ball in balls) {
        if (ball.sorted || ball.isFrozen || movedIds.contains(ball.id)) {
          continue;
        }
        final currentCell = conveyor.cellAt(ball.x, ball.y);
        if (currentCell == null) continue;

        if (currentCell.type == CellType.buffer &&
            !_releasedBuffers.contains(currentCell.coordKey)) {
          continue;
        }

        final next = conveyor.nextCell(ball.x, ball.y, ballColor: ball.color);
        if (next == null) continue;
        final (nx, ny) = next;
        final nextKey = ConveyorManager.key(nx, ny);

        if (occupied.containsKey(nextKey)) continue;

        final targetCell = conveyor.cellAt(nx, ny);
        if (targetCell == null || !conveyor.isCellOpen(nx, ny)) continue;

        // Smart switch check allowing routing through Painters, Portals, Buffers,
        // Keys, Fragile Glass, Filters, Swappers, and downstream switches.
        if (currentCell.type == CellType.switchTile) {
          if (!_branchCanAccept(
            nx,
            ny,
            ball.color,
            visited: {ConveyorManager.key(ball.x, ball.y)},
          )) {
            ball.rejectPulse = true;
            if (_reportedRejectIds.add(ball.id)) {
              mistakes++;
              events.add(SimulationEvent(
                type: SimulationEventType.ballRejected,
                x: nx,
                y: ny,
                color: ball.color,
              ));
            }
            continue;
          }
        }

        if (targetCell.type == CellType.exit) {
          final bin = containerById(targetCell.containerId);
          if (bin == null || !bin.accepts(ball.color)) {
            ball.rejectPulse = true;
            if (_reportedRejectIds.add(ball.id)) {
              mistakes++;
              events.add(SimulationEvent(
                type: SimulationEventType.ballRejected,
                x: nx,
                y: ny,
                color: ball.color,
                containerId: bin?.id,
              ));
            }
            continue;
          }
        }

        final oldKey = ConveyorManager.key(ball.x, ball.y);
        occupied.remove(oldKey);
        _releasedBuffers.remove(oldKey);

        // Fragile Glass breaks when a ball LEAVES it!
        if (currentCell.type == CellType.fragile) {
          conveyor.brokenTiles.add(oldKey);
          events.add(SimulationEvent(
            type: SimulationEventType.tileBroken,
            x: currentCell.x,
            y: currentCell.y,
          ));
        }

        final wasPortal =
            currentCell.type == CellType.portal && !currentCell.isPortalOut;
        ball.x = nx;
        ball.y = ny;
        occupied[nextKey] = ball.id;
        movedIds.add(ball.id);
        _reportedRejectIds.remove(ball.id);
        progressed = true;

        if (wasPortal) {
          ball.prevX = nx;
          ball.prevY = ny;
          ball.teleportFlash = true;
          events.add(SimulationEvent(
            type: SimulationEventType.ballTeleported,
            x: nx,
            y: ny,
            color: ball.color,
          ));
        } else {
          events.add(SimulationEvent(
            type: SimulationEventType.ballMoved,
            x: nx,
            y: ny,
            color: ball.color,
          ));
        }

        // Paint Gate
        if (targetCell.type == CellType.painter &&
            targetCell.paintColor != null &&
            !ball.isRainbow &&
            ball.color != targetCell.paintColor) {
          ball.color = targetCell.paintColor!;
          ball.paintFlash = true;
          events.add(SimulationEvent(
            type: SimulationEventType.ballPainted,
            x: nx,
            y: ny,
            color: ball.color,
          ));
        }

        // Golden Key Valve — unlocks ALL locked containers!
        if (targetCell.type == CellType.keyTile &&
            collectedKeys.add(targetCell.coordKey)) {
          events.add(SimulationEvent(
            type: SimulationEventType.keyCollected,
            x: nx,
            y: ny,
          ));
          for (final bin in containers) {
            if (bin.isLocked) {
              bin.lockedByColor = null;
              events.add(SimulationEvent(
                type: SimulationEventType.containerUnlocked,
                color: bin.color,
                containerId: bin.id,
              ));
            }
          }
        }

        // Swapper Gate — auto-flips every switch on the board!
        if (targetCell.type == CellType.swapper) {
          conveyor.swapAllSwitches();
          events.add(SimulationEvent(
            type: SimulationEventType.switchesSwapped,
            x: nx,
            y: ny,
          ));
        }

        if (targetCell.type == CellType.buffer) {
          events.add(SimulationEvent(
            type: SimulationEventType.ballParked,
            x: nx,
            y: ny,
            color: ball.color,
          ));
        }
      }
    }

    // 3. Accept balls on exit cells
    for (final ball in balls) {
      if (ball.sorted) continue;
      final cell = conveyor.cellAt(ball.x, ball.y);
      if (cell != null && cell.type == CellType.exit) {
        _tryAcceptBall(ball, cell.containerId, events);
      }
    }

    if (isWon) {
      events.add(const SimulationEvent(type: SimulationEventType.levelWon));
    }

    return events;
  }

  void _tryAcceptBall(
    Ball ball,
    String? containerId,
    List<SimulationEvent> events,
  ) {
    final bin = containerById(containerId);
    if (bin != null && bin.accepts(ball.color)) {
      ball.sorted = true;
      comboCount++;
      bin.filledBalls.add(ball.color);
      _reportedRejectIds.remove(ball.id);
      events.add(SimulationEvent(
        type: SimulationEventType.ballEntered,
        x: ball.x,
        y: ball.y,
        color: ball.color,
        containerId: bin.id,
      ));

      if (bin.isFull) {
        events.add(SimulationEvent(
          type: SimulationEventType.containerFull,
          x: ball.x,
          y: ball.y,
          color: bin.color,
          containerId: bin.id,
        ));
        for (final other in containers) {
          if (other.lockedByColor == bin.color) {
            other.lockedByColor = null;
            events.add(SimulationEvent(
              type: SimulationEventType.containerUnlocked,
              color: other.color,
              containerId: other.id,
            ));
          }
        }
        for (final otherBall in balls) {
          if (otherBall.frozenByColor == bin.color) {
            otherBall.frozenByColor = null;
            events.add(SimulationEvent(
              type: SimulationEventType.ballThawed,
              x: otherBall.x,
              y: otherBall.y,
              color: otherBall.color,
            ));
          }
        }
      }
    } else {
      ball.rejectPulse = true;
      if (_reportedRejectIds.add(ball.id)) {
        mistakes++;
        events.add(SimulationEvent(
          type: SimulationEventType.ballRejected,
          x: ball.x,
          y: ball.y,
          color: ball.color,
          containerId: bin?.id,
        ));
      }
    }
  }

  List<SimulationEvent> settle({int maxSteps = 55}) {
    final allEvents = <SimulationEvent>[];
    for (int i = 0; i < maxSteps; i++) {
      final ev = step();
      allEvents.addAll(ev);
      if (isWon) break;
      final changed = ev.any((e) =>
          e.type == SimulationEventType.ballMoved ||
          e.type == SimulationEventType.ballEntered ||
          e.type == SimulationEventType.ballPainted ||
          e.type == SimulationEventType.ballTeleported ||
          e.type == SimulationEventType.tileBroken ||
          e.type == SimulationEventType.keyCollected ||
          e.type == SimulationEventType.switchesSwapped ||
          e.type == SimulationEventType.containerUnlocked ||
          e.type == SimulationEventType.ballThawed);
      if (!changed) break;
    }
    return allEvents;
  }

  bool _branchCanAccept(
    int x,
    int y,
    BallColor ballColor, {
    required Set<String> visited,
  }) {
    int cx = x;
    int cy = y;
    BallColor simulatedColor = ballColor;
    int ballsInChute = 0;
    final localVisited = <String>{...visited};

    while (true) {
      final ck = ConveyorManager.key(cx, cy);
      if (!localVisited.add(ck)) return false;

      final c = conveyor.cellAt(cx, cy);
      if (c == null || !conveyor.isCellOpen(cx, cy)) return false;

      // Buffer bay accepts entry as long as it is empty
      if (c.type == CellType.buffer) {
        return ballAt(cx, cy) == null;
      }

      // Golden Key & Swapper lanes are always strategically enterable
      if (c.type == CellType.keyTile && !collectedKeys.contains(ck)) {
        return true;
      }
      if (c.type == CellType.swapper) {
        return true;
      }

      // Painter budget check
      if (c.type == CellType.painter &&
          c.paintColor != null &&
          simulatedColor != BallColor.rainbow) {
        final targetPaint = c.paintColor!;
        final remainingForPaint = containers
            .where((bin) => !bin.isFull && bin.color == targetPaint)
            .fold<int>(0, (sum, bin) => sum + bin.remainingSlots);
        final activeOfPaint = balls
            .where((b) => !b.sorted && b.color == targetPaint)
            .length;
        if (activeOfPaint >= remainingForPaint) {
          return false;
        }
        simulatedColor = targetPaint;
      }

      if (ballAt(cx, cy) != null) {
        ballsInChute++;
      }

      if (c.type == CellType.exit) {
        final bin = containerById(c.containerId);
        if (bin == null || !bin.accepts(simulatedColor)) return false;
        return bin.remainingSlots > ballsInChute;
      }

      if (c.type == CellType.switchTile) {
        for (final d in conveyor.validDirsForSwitch(c)) {
          if (_branchCanAccept(
            cx + d.dx,
            cy + d.dy,
            simulatedColor,
            visited: localVisited,
          )) {
            return true;
          }
        }
        return false;
      }

      final next = conveyor.nextCell(cx, cy, ballColor: simulatedColor);
      if (next == null) return false;
      cx = next.$1;
      cy = next.$2;
    }
  }
}
