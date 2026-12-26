import 'ball.dart';
import 'container_bin.dart';
import 'enums.dart';

class GameSnapshot {
  final int levelId;
  final bool isDaily;
  final String? dailyDateKey;
  final List<Ball> balls;
  final Map<String, Direction> switchDirs;
  final List<ContainerBin> containers;
  final int moves;

  const GameSnapshot({
    required this.levelId,
    required this.balls,
    required this.switchDirs,
    required this.containers,
    required this.moves,
    this.isDaily = false,
    this.dailyDateKey,
  });

  Map<String, dynamic> toJson() => {
        'levelId': levelId,
        'isDaily': isDaily,
        if (dailyDateKey != null) 'dailyDateKey': dailyDateKey,
        'balls': balls.map((b) => b.toJson()).toList(),
        'switchDirs': switchDirs.map((k, v) => MapEntry(k, v.key)),
        'containers': containers.map((c) => c.toJson()).toList(),
        'moves': moves,
      };

  factory GameSnapshot.fromJson(Map<String, dynamic> json) => GameSnapshot(
        levelId: (json['levelId'] as num).toInt(),
        isDaily: (json['isDaily'] as bool?) ?? false,
        dailyDateKey: json['dailyDateKey'] as String?,
        balls: (json['balls'] as List<dynamic>)
            .map((e) => Ball.fromJson(e as Map<String, dynamic>))
            .toList(),
        switchDirs: (json['switchDirs'] as Map<String, dynamic>).map(
          (k, v) => MapEntry(k, Direction.fromKey(v as String)),
        ),
        containers: (json['containers'] as List<dynamic>)
            .map((e) => ContainerBin.fromJson(e as Map<String, dynamic>))
            .toList(),
        moves: (json['moves'] as num).toInt(),
      );
}
