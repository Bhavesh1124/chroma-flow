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
  final Set<int> _reportedRejectIds = {};

  SortingMachine(this.level) {
    reset();
  }

  void reset() {
    conveyor = ConveyorManager(level);
    balls = level.initialBalls.map((b) => b.clone()).toList();
    containers = level.containers.map((c) => c.clone()).toList();
    moves = 0;
    _reportedRejectIds.clear();
  }

  GameSnapshot takeSnapshot() => GameSnapshot(
        levelId: level.id,
        isDaily: level.isDaily,
        dailyDateKey: level.dailyDateKey,
        balls: balls.map((b) => b.clone()).toList(),
        switchDirs: conveyor.snapshotSwitchDirs(),
        containers: containers.map((c) => c.clone()).toList(),
        moves: moves,
      );

  void restoreSnapshot(GameSnapshot snap) {
    balls = snap.balls.map((b) => b.clone()).toList();
    containers = snap.containers.map((c) => c.clone()).toList();
    conveyor.restoreSwitchDirs(snap.switchDirs);
    moves = snap.moves;
    _reportedRejectIds.clear();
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

  /// Player action: taps a switch tile to cycle its direction.
  /// Returns true if the switch rotated (counts as 1 valid move).
  bool tapSwitch(int x, int y, {bool countMove = true}) {
    final rotated = conveyor.rotateSwitch(x, y);
    if (rotated) {
      if (countMove) moves += 1;
      _reportedRejectIds.clear();
    }
    return rotated;
  }

  /// Advances the sorting simulation by one discrete grid tick.
  /// Guarantees no overlaps, no ball loss, and deterministic behavior.
  List<SimulationEvent> step() {
    final events = <SimulationEvent>[];

    // Record previous coordinates for smooth interpolation
    for (final ball in balls) {
      ball.prevX = ball.x;
      ball.prevY = ball.y;
      ball.rejectPulse = false;
    }

    if (isWon) return events;

    // 1. Check balls currently standing on exit cells
    final activeBalls = balls.where((b) => !b.sorted).toList();
    for (final ball in activeBalls) {
      final cell = conveyor.cellAt(ball.x, ball.y);
      if (cell != null && cell.type == CellType.exit) {
        final bin = containerById(cell.containerId);
        if (bin != null && bin.accepts(ball.color)) {
          ball.sorted = true;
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
            // Unlock any containers waiting on this color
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
            // Thaw any frozen balls waiting on this color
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
          // Rejected: wrong color, locked, or full container
          ball.rejectPulse = true;
          if (_reportedRejectIds.add(ball.id)) {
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
    }

    if (isWon) {
      events.add(const SimulationEvent(type: SimulationEventType.levelWon));
      return events;
    }

    // 2. Move remaining active, unfrozen balls along conveyors/switches.
    // Iterate until no more moves can happen in this tick (respecting 1 step per ball).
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
        final next = conveyor.nextCell(ball.x, ball.y);
        if (next == null) continue;
        final (nx, ny) = next;
        final nextKey = ConveyorManager.key(nx, ny);

        if (occupied.containsKey(nextKey)) continue;

        final targetCell = conveyor.cellAt(nx, ny);
        if (targetCell == null || !targetCell.isWalkable) continue;

        final currentCell = conveyor.cellAt(ball.x, ball.y);
        // Smart switch safety: never let a ball enter a one-way exit chute
        // that leads directly to a wrong, full, or locked container.
        // The ball waits cleanly on the switch until the player rotates it.
        if (currentCell != null && currentCell.type == CellType.switchTile) {
          if (!_branchCanAccept(nx, ny, ball.color, visited: {ConveyorManager.key(ball.x, ball.y)})) {
            ball.rejectPulse = true;
            if (_reportedRejectIds.add(ball.id)) {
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

        // If stepping onto an exit cell whose container cannot accept this ball,
        // stop cleanly in previous valid cell with feedback instead of trapping it.
        if (targetCell.type == CellType.exit) {
          final bin = containerById(targetCell.containerId);
          if (bin == null || !bin.accepts(ball.color)) {
            ball.rejectPulse = true;
            if (_reportedRejectIds.add(ball.id)) {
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

        // Advance ball one grid cell
        final oldKey = ConveyorManager.key(ball.x, ball.y);
        occupied.remove(oldKey);
        ball.x = nx;
        ball.y = ny;
        occupied[nextKey] = ball.id;
        movedIds.add(ball.id);
        _reportedRejectIds.remove(ball.id);
        progressed = true;

        events.add(SimulationEvent(
          type: SimulationEventType.ballMoved,
          x: nx,
          y: ny,
          color: ball.color,
        ));
      }
    }

    // 3. Immediately accept any ball that just arrived at a valid exit cell
    for (final ball in balls) {
      if (ball.sorted) continue;
      final cell = conveyor.cellAt(ball.x, ball.y);
      if (cell != null && cell.type == CellType.exit) {
        final bin = containerById(cell.containerId);
        if (bin != null && bin.accepts(ball.color)) {
          ball.sorted = true;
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
        }
      }
    }

    if (isWon) {
      events.add(const SimulationEvent(type: SimulationEventType.levelWon));
    }

    return events;
  }

  /// Runs ticks until no ball moves or enters a container (bounded to avoid loops).
  List<SimulationEvent> settle({int maxSteps = 40}) {
    final allEvents = <SimulationEvent>[];
    for (int i = 0; i < maxSteps; i++) {
      final ev = step();
      allEvents.addAll(ev);
      if (isWon) break;
      final changed = ev.any((e) =>
          e.type == SimulationEventType.ballMoved ||
          e.type == SimulationEventType.ballEntered ||
          e.type == SimulationEventType.containerUnlocked ||
          e.type == SimulationEventType.ballThawed);
      if (!changed) break;
    }
    return allEvents;
  }

  /// Returns true if following the conveyor path starting at ([x], [y])
  /// can reach an accepting exit container for [ballColor] directly or
  /// via a downstream switch, accounting for balls already en route in a
  /// direct single-lane chute.
  bool _branchCanAccept(
    int x,
    int y,
    BallColor ballColor, {
    required Set<String> visited,
  }) {
    final k = ConveyorManager.key(x, y);
    if (!visited.add(k)) return false;
    final cell = conveyor.cellAt(x, y);
    if (cell == null || !cell.isWalkable) return false;

    if (cell.type == CellType.exit) {
      final bin = containerById(cell.containerId);
      return bin != null && bin.accepts(ballColor);
    }

    if (cell.type == CellType.switchTile) {
      for (final d in conveyor.validDirsForSwitch(cell)) {
        if (_branchCanAccept(
          x + d.dx,
          y + d.dy,
          ballColor,
          visited: visited,
        )) {
          return true;
        }
      }
      return false;
    }

    // Direct non-switch lane: walk forward to find if it ends at a single exit
    // while counting how many balls are already occupying this chute.
    int cx = x;
    int cy = y;
    int ballsInChute = 0;
    final localVisited = <String>{...visited};
    while (true) {
      if (balls.any((b) => !b.sorted && b.x == cx && b.y == cy)) {
        ballsInChute++;
      }
      final c = conveyor.cellAt(cx, cy);
      if (c == null || !c.isWalkable) return false;
      if (c.type == CellType.exit) {
        final bin = containerById(c.containerId);
        if (bin == null || !bin.accepts(ballColor)) return false;
        return bin.remainingSlots > ballsInChute;
      }
      if (c.type == CellType.switchTile) {
        for (final d in conveyor.validDirsForSwitch(c)) {
          if (_branchCanAccept(
            cx + d.dx,
            cy + d.dy,
            ballColor,
            visited: localVisited,
          )) {
            return true;
          }
        }
        return false;
      }
      final next = conveyor.nextCell(cx, cy);
      if (next == null) return false;
      final nk = ConveyorManager.key(next.$1, next.$2);
      if (!localVisited.add(nk)) return false;
      cx = next.$1;
      cy = next.$2;
    }
  }
}
