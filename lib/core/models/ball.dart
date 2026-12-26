import 'enums.dart';

class Ball {
  final int id;
  BallColor color; // Can change when passing through a Paint Gate!
  int x;
  int y;
  int prevX;
  int prevY;
  bool sorted;
  BallColor? frozenByColor; // Unfreezes when this color container becomes full
  bool rejectPulse;
  bool paintFlash;
  bool teleportFlash;

  Ball({
    required this.id,
    required this.color,
    required this.x,
    required this.y,
    int? prevX,
    int? prevY,
    this.sorted = false,
    this.frozenByColor,
    this.rejectPulse = false,
    this.paintFlash = false,
    this.teleportFlash = false,
  })  : prevX = prevX ?? x,
        prevY = prevY ?? y;

  bool get isFrozen => frozenByColor != null;
  bool get isRainbow => color == BallColor.rainbow;

  Ball clone() => Ball(
        id: id,
        color: color,
        x: x,
        y: y,
        prevX: prevX,
        prevY: prevY,
        sorted: sorted,
        frozenByColor: frozenByColor,
        rejectPulse: rejectPulse,
        paintFlash: paintFlash,
        teleportFlash: teleportFlash,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'color': color.key,
        'x': x,
        'y': y,
        'sorted': sorted,
        if (frozenByColor != null) 'frozenByColor': frozenByColor!.key,
      };

  factory Ball.fromJson(Map<String, dynamic> json) => Ball(
        id: (json['id'] as num).toInt(),
        color: BallColor.fromKey(json['color'] as String),
        x: (json['x'] as num).toInt(),
        y: (json['y'] as num).toInt(),
        sorted: (json['sorted'] as bool?) ?? false,
        frozenByColor: json['frozenByColor'] != null
            ? BallColor.fromKey(json['frozenByColor'] as String)
            : null,
      );
}
