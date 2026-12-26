import 'enums.dart';

class GridCell {
  final int x;
  final int y;
  final CellType type;
  final Direction dir;
  final List<Direction> allowedDirs;
  final String? containerId;

  const GridCell({
    required this.x,
    required this.y,
    required this.type,
    this.dir = Direction.right,
    this.allowedDirs = const [],
    this.containerId,
  });

  String get coordKey => '$x,$y';

  bool get isWalkable =>
      type == CellType.conveyor ||
      type == CellType.switchTile ||
      type == CellType.spawn ||
      type == CellType.exit;

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'type': type.name,
        'dir': dir.key,
        if (allowedDirs.isNotEmpty)
          'allowedDirs': allowedDirs.map((d) => d.key).toList(),
        if (containerId != null) 'containerId': containerId,
      };

  factory GridCell.fromJson(Map<String, dynamic> json) => GridCell(
        x: (json['x'] as num).toInt(),
        y: (json['y'] as num).toInt(),
        type: CellType.fromKey(json['type'] as String),
        dir: json['dir'] != null
            ? Direction.fromKey(json['dir'] as String)
            : Direction.right,
        allowedDirs: (json['allowedDirs'] as List<dynamic>?)
                ?.map((e) => Direction.fromKey(e as String))
                .toList() ??
            const [],
        containerId: json['containerId'] as String?,
      );
}
