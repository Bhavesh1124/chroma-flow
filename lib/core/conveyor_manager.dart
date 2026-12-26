import 'models/cell.dart';
import 'models/enums.dart';
import 'models/level_data.dart';

class ConveyorManager {
  final int cols;
  final int rows;
  final Map<String, GridCell> _cells = {};
  final Map<String, Direction> switchDirs = {};
  final Map<String, GridCell> _portalOuts = {};
  final Set<String> brokenTiles = {};

  ConveyorManager(LevelData level)
      : cols = level.cols,
        rows = level.rows {
    for (final cell in level.cells) {
      _cells[cell.coordKey] = cell;
      if (cell.type == CellType.switchTile) {
        switchDirs[cell.coordKey] = cell.dir;
      }
      if (cell.type == CellType.portal &&
          cell.portalId != null &&
          cell.isPortalOut) {
        _portalOuts[cell.portalId!] = cell;
      }
    }
  }

  static String key(int x, int y) => '$x,$y';

  bool isInBounds(int x, int y) => x >= 0 && y >= 0 && x < cols && y < rows;

  bool isBroken(int x, int y) => brokenTiles.contains(key(x, y));

  GridCell? cellAt(int x, int y) => _cells[key(x, y)];

  Iterable<GridCell> get allCells => _cells.values;

  Iterable<GridCell> get switchCells =>
      _cells.values.where((c) => c.type == CellType.switchTile);

  Iterable<GridCell> get bufferCells =>
      _cells.values.where((c) => c.type == CellType.buffer);

  GridCell? portalExitFor(String? portalId) =>
      portalId != null ? _portalOuts[portalId] : null;

  bool isCellOpen(int x, int y) {
    final c = cellAt(x, y);
    if (c == null || !c.isWalkable) return false;
    return !isBroken(x, y);
  }

  Direction? directionAt(int x, int y, {BallColor? ballColor}) {
    final cell = cellAt(x, y);
    if (cell == null || !cell.isWalkable || isBroken(x, y)) return null;
    if (cell.type == CellType.switchTile) {
      return switchDirs[cell.coordKey] ?? cell.dir;
    }
    if (cell.type == CellType.filter &&
        ballColor != null &&
        cell.paintColor != null) {
      if (ballColor == cell.paintColor || ballColor == BallColor.rainbow) {
        return cell.dir;
      }
      return cell.altDir ?? cell.dir;
    }
    if (cell.type == CellType.exit) return null;
    return cell.dir;
  }

  List<Direction> validDirsForSwitch(GridCell cell) {
    if (cell.type != CellType.switchTile) return const [];
    final candidates =
        cell.allowedDirs.isNotEmpty ? cell.allowedDirs : Direction.values;
    final valid = <Direction>[];
    for (final d in candidates) {
      final nx = cell.x + d.dx;
      final ny = cell.y + d.dy;
      if (isInBounds(nx, ny) && isCellOpen(nx, ny)) {
        valid.add(d);
      }
    }
    return valid;
  }

  bool rotateSwitch(int x, int y) {
    final cell = cellAt(x, y);
    if (cell == null || cell.type != CellType.switchTile) return false;
    final valid = validDirsForSwitch(cell);
    if (valid.length <= 1) return false;
    final current = switchDirs[cell.coordKey] ?? cell.dir;
    final idx = valid.indexOf(current);
    final next = valid[(idx + 1) % valid.length];
    switchDirs[cell.coordKey] = next;
    return next != current;
  }

  /// Rotates EVERY switch on the board by 1 step (triggered by Swapper Gate).
  int swapAllSwitches() {
    int count = 0;
    for (final sw in switchCells) {
      if (rotateSwitch(sw.x, sw.y)) count++;
    }
    return count;
  }

  void restoreSwitchDirs(Map<String, Direction> saved) {
    for (final cell in switchCells) {
      final restored = saved[cell.coordKey];
      if (restored != null) {
        switchDirs[cell.coordKey] = restored;
      }
    }
  }

  Map<String, Direction> snapshotSwitchDirs() =>
      Map<String, Direction>.from(switchDirs);

  (int, int)? nextCell(int x, int y, {BallColor? ballColor}) {
    final cell = cellAt(x, y);
    if (cell == null || !cell.isWalkable || isBroken(x, y)) return null;
    if (cell.type == CellType.portal && !cell.isPortalOut) {
      final out = portalExitFor(cell.portalId);
      if (out != null) return (out.x, out.y);
      return null;
    }
    final dir = directionAt(x, y, ballColor: ballColor);
    if (dir == null) return null;
    final nx = x + dir.dx;
    final ny = y + dir.dy;
    if (!isInBounds(nx, ny)) return null;
    if (!isCellOpen(nx, ny)) return null;
    return (nx, ny);
  }
}
