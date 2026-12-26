import 'dart:math' as math;

import 'models/ball.dart';
import 'models/cell.dart';
import 'models/container_bin.dart';
import 'models/enums.dart';
import 'models/level_data.dart';

class DailyPuzzleGenerator {
  static String formatDateKey(DateTime date) {
    final y = date.year.toString().padLeft(4, '0');
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '$y-$m-$d';
  }

  static int dateSeed(String dateKey) {
    int hash = 2166136261;
    for (final unit in dateKey.codeUnits) {
      hash ^= unit;
      hash = (hash * 16777619) & 0x7FFFFFFF;
    }
    return hash;
  }

  /// Deterministically builds a guaranteed-solvable daily puzzle using
  /// the device's local calendar date ([date]) as seed.
  /// Picks from the verified mid/late-game base levels and applies a
  /// deterministic color permutation so each day feels fresh and offline-safe.
  static LevelData generateForDate(DateTime date, List<LevelData> baseLevels) {
    final dateKey = formatDateKey(date);
    final seed = dateSeed(dateKey);
    final rng = math.Random(seed);

    // Pick from verified levels 6..30 (or any available pool)
    final candidates = baseLevels.where((l) => l.id >= 6).toList();
    final pool = candidates.isNotEmpty ? candidates : baseLevels;
    final template = pool[rng.nextInt(pool.length)];

    // Deterministic color permutation across the 5 primary colors
    final primaries = [
      BallColor.coral,
      BallColor.yellow,
      BallColor.blue,
      BallColor.mint,
      BallColor.purple,
    ];
    final shuffled = List<BallColor>.from(primaries)..shuffle(rng);
    final colorMap = <BallColor, BallColor>{
      BallColor.rainbow: BallColor.rainbow,
    };
    for (int i = 0; i < primaries.length; i++) {
      colorMap[primaries[i]] = shuffled[i];
    }

    BallColor mapColor(BallColor c) => colorMap[c] ?? c;

    return LevelData(
      id: 1000 + (seed % 9000),
      title: 'Daily · $dateKey',
      difficulty: template.difficulty,
      cols: template.cols,
      rows: template.rows,
      targetMoves: template.targetMoves,
      twoStarMargin: template.twoStarMargin,
      cells: template.cells
          .map((c) => GridCell(
                x: c.x,
                y: c.y,
                type: c.type,
                dir: c.dir,
                allowedDirs: List<Direction>.from(c.allowedDirs),
                containerId: c.containerId,
                paintColor:
                    c.paintColor != null ? mapColor(c.paintColor!) : null,
                portalId: c.portalId,
                isPortalOut: c.isPortalOut,
                label: c.label,
                altDir: c.altDir,
              ))
          .toList(),
      initialBalls: template.initialBalls
          .map((b) => Ball(
                id: b.id,
                color: mapColor(b.color),
                x: b.x,
                y: b.y,
                frozenByColor: b.frozenByColor != null
                    ? mapColor(b.frozenByColor!)
                    : null,
              ))
          .toList(),
      containers: template.containers
          .map((c) => ContainerBin(
                id: c.id,
                color: mapColor(c.color),
                capacity: c.capacity,
                lockedByColor: c.lockedByColor != null
                    ? mapColor(c.lockedByColor!)
                    : null,
              ))
          .toList(),
      mechanicBadge: 'Daily Challenge',
      isDaily: true,
      dailyDateKey: dateKey,
    );
  }
}
