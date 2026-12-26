import 'ball.dart';
import 'cell.dart';
import 'container_bin.dart';
import 'enums.dart';

class LevelData {
  final int id;
  final String title;
  final Difficulty difficulty;
  final int cols;
  final int rows;
  final int targetMoves;
  final int twoStarMargin;
  final List<GridCell> cells;
  final List<Ball> initialBalls;
  final List<ContainerBin> containers;
  final String? tutorialText;
  final String? mechanicBadge;
  final bool isDaily;
  final String? dailyDateKey;

  const LevelData({
    required this.id,
    required this.title,
    required this.difficulty,
    required this.cols,
    required this.rows,
    required this.targetMoves,
    this.twoStarMargin = 2,
    required this.cells,
    required this.initialBalls,
    required this.containers,
    this.tutorialText,
    this.mechanicBadge,
    this.isDaily = false,
    this.dailyDateKey,
  });

  int calculateStars(int movesUsed) {
    if (movesUsed <= targetMoves) return 3;
    if (movesUsed <= targetMoves + twoStarMargin) return 2;
    return 1;
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'difficulty': difficulty.name,
        'cols': cols,
        'rows': rows,
        'targetMoves': targetMoves,
        'twoStarMargin': twoStarMargin,
        'cells': cells.map((c) => c.toJson()).toList(),
        'initialBalls': initialBalls.map((b) => b.toJson()).toList(),
        'containers': containers.map((c) => c.toJson()).toList(),
        if (tutorialText != null) 'tutorialText': tutorialText,
        if (mechanicBadge != null) 'mechanicBadge': mechanicBadge,
      };

  factory LevelData.fromJson(Map<String, dynamic> json) => LevelData(
        id: (json['id'] as num).toInt(),
        title: json['title'] as String,
        difficulty: Difficulty.fromKey(json['difficulty'] as String),
        cols: (json['cols'] as num).toInt(),
        rows: (json['rows'] as num).toInt(),
        targetMoves: (json['targetMoves'] as num).toInt(),
        twoStarMargin: (json['twoStarMargin'] as num?)?.toInt() ?? 2,
        cells: (json['cells'] as List<dynamic>)
            .map((e) => GridCell.fromJson(e as Map<String, dynamic>))
            .toList(),
        initialBalls: (json['initialBalls'] as List<dynamic>)
            .map((e) => Ball.fromJson(e as Map<String, dynamic>))
            .toList(),
        containers: (json['containers'] as List<dynamic>)
            .map((e) => ContainerBin.fromJson(e as Map<String, dynamic>))
            .toList(),
        tutorialText: json['tutorialText'] as String?,
        mechanicBadge: json['mechanicBadge'] as String?,
      );
}
