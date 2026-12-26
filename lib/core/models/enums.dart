import 'dart:math' as math;

enum BallColor {
  coral,
  yellow,
  blue,
  mint,
  purple,
  rainbow;

  String get key => name;

  String get label {
    switch (this) {
      case BallColor.coral:
        return 'Coral';
      case BallColor.yellow:
        return 'Yellow';
      case BallColor.blue:
        return 'Blue';
      case BallColor.mint:
        return 'Mint';
      case BallColor.purple:
        return 'Purple';
      case BallColor.rainbow:
        return 'Rainbow';
    }
  }

  static BallColor fromKey(String key) {
    return BallColor.values.firstWhere(
      (c) => c.name == key.toLowerCase(),
      orElse: () => BallColor.coral,
    );
  }
}

enum Direction {
  up,
  right,
  down,
  left;

  int get dx {
    switch (this) {
      case Direction.right:
        return 1;
      case Direction.left:
        return -1;
      case Direction.up:
      case Direction.down:
        return 0;
    }
  }

  int get dy {
    switch (this) {
      case Direction.down:
        return 1;
      case Direction.up:
        return -1;
      case Direction.left:
      case Direction.right:
        return 0;
    }
  }

  double get angleRadians {
    switch (this) {
      case Direction.right:
        return 0;
      case Direction.down:
        return math.pi / 2;
      case Direction.left:
        return math.pi;
      case Direction.up:
        return -math.pi / 2;
    }
  }

  String get key => name;

  Direction get opposite {
    switch (this) {
      case Direction.up:
        return Direction.down;
      case Direction.down:
        return Direction.up;
      case Direction.left:
        return Direction.right;
      case Direction.right:
        return Direction.left;
    }
  }

  static Direction fromKey(String key) {
    return Direction.values.firstWhere(
      (d) => d.name == key.toLowerCase(),
      orElse: () => Direction.right,
    );
  }
}

enum CellType {
  empty,
  conveyor,
  switchTile,
  obstacle,
  spawn,
  exit,
  painter, // Changes any non-rainbow ball passing through to paintColor
  portal, // Teleports ball to matching portalId partner
  buffer, // Temporary parking slot! Holds 1 ball until released or full
  bridge, // Lets lanes cross
  fragile, // Breaks into an obstacle after 1 ball crosses it!
  keyTile, // Golden key: passing a ball unlocks ALL locked containers!
  filter, // Lets matching paintColor go forward; diverts others to altDir!
  swapper; // Auto-rotates every switch on the board when a ball crosses!

  static CellType fromKey(String key) {
    switch (key) {
      case 'switch':
      case 'switchTile':
        return CellType.switchTile;
      case 'conveyor':
        return CellType.conveyor;
      case 'obstacle':
        return CellType.obstacle;
      case 'spawn':
        return CellType.spawn;
      case 'exit':
        return CellType.exit;
      case 'painter':
        return CellType.painter;
      case 'portal':
        return CellType.portal;
      case 'buffer':
        return CellType.buffer;
      case 'bridge':
        return CellType.bridge;
      case 'fragile':
        return CellType.fragile;
      case 'keyTile':
      case 'key':
        return CellType.keyTile;
      case 'filter':
        return CellType.filter;
      case 'swapper':
        return CellType.swapper;
      default:
        return CellType.empty;
    }
  }
}

enum ChallengeMode {
  normal, // Relaxed: unlimited moves & mistakes
  hard, // Strict move limit (targetMoves + 3)
  expert; // Strict move limit (targetMoves + 1) + 3 mistakes max!

  String get label {
    switch (this) {
      case ChallengeMode.normal:
        return 'NORMAL';
      case ChallengeMode.hard:
        return 'HARD';
      case ChallengeMode.expert:
        return 'EXPERT';
    }
  }

  static ChallengeMode fromKey(String key) {
    return ChallengeMode.values.firstWhere(
      (m) => m.name == key.toLowerCase(),
      orElse: () => ChallengeMode.normal,
    );
  }
}

enum FlowSpeed {
  step, // Manual turn-by-turn stepping
  normal, // 1x speed (280ms)
  fast; // 2x speed (145ms)

  String get label {
    switch (this) {
      case FlowSpeed.step:
        return 'STEP';
      case FlowSpeed.normal:
        return '1x';
      case FlowSpeed.fast:
        return '2x';
    }
  }

  int get tickMs {
    switch (this) {
      case FlowSpeed.step:
        return 0;
      case FlowSpeed.normal:
        return 280;
      case FlowSpeed.fast:
        return 145;
    }
  }
}

enum GamePhase {
  playing,
  paused,
  victory,
  jammed,
  failed,
}

enum Difficulty {
  easy,
  medium,
  hard,
  expert;

  String get label {
    switch (this) {
      case Difficulty.easy:
        return 'Easy';
      case Difficulty.medium:
        return 'Medium';
      case Difficulty.hard:
        return 'Hard';
      case Difficulty.expert:
        return 'Expert';
    }
  }

  static Difficulty fromKey(String key) {
    return Difficulty.values.firstWhere(
      (d) => d.name == key.toLowerCase(),
      orElse: () => Difficulty.easy,
    );
  }
}

enum SimulationEventType {
  ballMoved,
  ballEntered,
  ballRejected,
  ballPainted,
  ballTeleported,
  ballParked,
  tileBroken,
  keyCollected,
  switchesSwapped,
  containerFull,
  containerUnlocked,
  ballThawed,
  levelWon,
  levelJammed,
  levelFailed,
}

class SimulationEvent {
  final SimulationEventType type;
  final int x;
  final int y;
  final BallColor? color;
  final String? containerId;

  const SimulationEvent({
    required this.type,
    this.x = 0,
    this.y = 0,
    this.color,
    this.containerId,
  });
}
