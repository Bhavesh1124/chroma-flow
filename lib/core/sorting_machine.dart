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
  int comboCount = 0;
  final Set<int> _reportedRejectIds = {};

  /// Buffer cells that currently have a ball explicitly released by the player.
  final Set<String> _releasedBuffers = {};

  SortingMachine(this.level) {
    reset();
  }

  void reset() {
    conveyor = ConveyorManager(level);
    balls = level.initialBalls.map((b) => b.clone()).toList();
    containers = level.containers.map((c) => c.clone()).toList();
    moves = 0;
    comboCount = 0;
    _reportedRejectIds.clear();
    _releasedBuffers.clear();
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

  int get occupiedBuffers {
    int count = 0;
    for (final cell in conveyor.bufferCells) {
      if (balls.any((b) => !b.sorted && b.x == cell.x && b.y == cell.y)) {
        count++;
      }
    }
    return count;
  }

  int get totalBuffers => conveyor.bufferCells.length;

  Ball? ballAt(int x, int y) {
    for (final b in balls) {
      if (!b.sorted && b.x == x && b.y == y) return b;
    }
    return null;
  }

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

  /// Player action: taps an occupied Buffer Bay (or spawn gate) to release its ball.
  /// Returns true if a ball was released (counts as 1 valid move).
  bool tapBuffer(int x, int y, {bool countMove = true}) {
    final cell = conveyor.cellAt(x, y);
    if (cell == null || cell.type != CellType.buffer) return false;
    final b = ballAt(x, y);
    if (b == null || b.isFrozen) return false;
    final next = conveyor.nextCell(x, y);
    if (next == null) return false;
    if (ballAt(next.$1, next.$2) != null) return false;

    _releasedBuffers.add(cell.coordKey);
    if (countMove) moves += 1;
    _reportedRejectIds.clear();
    return true;
  }

  /// Advances the sorting simulation by one discrete grid tick.
  /// Handles conveyors, switches, Paint Gates, Teleporter Portals,
  /// Buffer Bays, Locked Containers, Frozen Balls, and Rainbow Wildcards.
  List<SimulationEvent> step() {
    final events = <SimulationEvent>[];

    // Reset per-tick visual flags and record previous coordinates
    for (final ball in balls) {
      ball.prevX = ball.x;
      ball.prevY = ball.y;
      ball.rejectPulse = false;
      ball.paintFlash = false;
      ball.teleportFlash = false;
    }

    if (isWon) return events;

    // 1. Check balls currently standing on exit cells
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

    // 2. Move active, unfrozen balls along conveyors/switches/painters/portals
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

        // Buffer bay holds ball until player explicitly taps to release it!
        if (currentCell.type == CellType.buffer &&
            !_releasedBuffers.contains(currentCell.coordKey)) {
          continue;
        }

        final next = conveyor.nextCell(ball.x, ball.y);
        if (next == null) continue;
        final (nx, ny) = next;
        final nextKey = ConveyorManager.key(nx, ny);

        if (occupied.containsKey(nextKey)) continue;

        final targetCell = conveyor.cellAt(nx, ny);
        if (targetCell == null || !targetCell.isWalkable) continue;

        // Smart switch safety: only block direct dead-end wrong/full/locked exits.
        // Painter gates, portals, buffer bays, and downstream switches are ALWAYS enterable
        // so players must THINK about color painting, teleporting, and buffering!
        if (currentCell.type == CellType.switchTile) {
          if (!_branchCanAccept(
            nx,
            ny,
            ball.color,
            visited: {ConveyorManager.key(ball.x, ball.y)},
          )) {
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

        // Prevent direct collision into wrong/full/locked exit cell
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

        // Advance ball
        final oldKey = ConveyorManager.key(ball.x, ball.y);
        occupied.remove(oldKey);
        _releasedBuffers.remove(oldKey);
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

        // Paint Gate transforms non-rainbow ball color!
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

        // Buffer Bay parked notification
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

    // 3. Accept any ball that just landed on a valid exit cell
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

  /// Runs ticks until no ball moves, paints, teleports, or enters a container.
  List<SimulationEvent> settle({int maxSteps = 50}) {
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
          e.type == SimulationEventType.containerUnlocked ||
          e.type == SimulationEventType.ballThawed);
      if (!changed) break;
    }
    return allEvents;
  }

  /// Smart branch check allowing routing through Painters (with simulated color),
  /// Portals, Buffer Bays (if empty), and downstream switches.
  /// Only prevents a ball from blindly entering a dead-end wrong/full/locked exit.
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
      if (c == null || !c.isWalkable) return false;

      // Buffer bay accepts entry as long as it is empty!
      if (c.type == CellType.buffer) {
        return ballAt(cx, cy) == null;
      }

      // Painter changes simulated ball color for downstream check!
      // Prevent over-painting more balls of paintColor than remaining bin capacity.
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

      final next = conveyor.nextCell(cx, cy);
      if (next == null) return false;
      cx = next.$1;
      cy = next.$2;
    }
  }
}
