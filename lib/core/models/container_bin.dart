import 'enums.dart';

class ContainerBin {
  final String id;
  final BallColor color;
  final int capacity;
  final List<BallColor> filledBalls;
  BallColor? lockedByColor; // Unlocks when this color container becomes full

  ContainerBin({
    required this.id,
    required this.color,
    required this.capacity,
    List<BallColor>? filledBalls,
    this.lockedByColor,
  }) : filledBalls = filledBalls != null ? List.from(filledBalls) : [];

  bool get isLocked => lockedByColor != null;
  bool get isFull => filledBalls.length >= capacity;
  int get remainingSlots => (capacity - filledBalls.length).clamp(0, capacity);

  bool accepts(BallColor ballColor) {
    if (isLocked || isFull) return false;
    return ballColor == color || ballColor == BallColor.rainbow;
  }

  ContainerBin clone() => ContainerBin(
        id: id,
        color: color,
        capacity: capacity,
        filledBalls: List<BallColor>.from(filledBalls),
        lockedByColor: lockedByColor,
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'color': color.key,
        'capacity': capacity,
        'filledBalls': filledBalls.map((c) => c.key).toList(),
        if (lockedByColor != null) 'lockedByColor': lockedByColor!.key,
      };

  factory ContainerBin.fromJson(Map<String, dynamic> json) => ContainerBin(
        id: json['id'] as String,
        color: BallColor.fromKey(json['color'] as String),
        capacity: (json['capacity'] as num).toInt(),
        filledBalls: (json['filledBalls'] as List<dynamic>?)
                ?.map((e) => BallColor.fromKey(e as String))
                .toList() ??
            [],
        lockedByColor: json['lockedByColor'] != null
            ? BallColor.fromKey(json['lockedByColor'] as String)
            : null,
      );
}
