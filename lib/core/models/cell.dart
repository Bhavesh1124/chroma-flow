import 'enums.dart';

class GridCell {
  final int x;
  final int y;
  final CellType type;
  final Direction dir;
  final List<Direction> allowedDirs;
  final String? containerId;
  final BallColor? paintColor; // For CellType.painter
  final String? portalId; // For CellType.portal (pair shares same portalId)
  final bool isPortalOut; // True if this is the exit end of a portal pair
  final String? label; // Optional short badge on spawn/dispenser

  const GridCell({
    required this.x,
    required this.y,
    required this.type,
    this.dir = Direction.right,
    this.allowedDirs = const [],
    this.containerId,
    this.paintColor,
    this.portalId,
    this.isPortalOut = false,
    this.label,
  });

  String get coordKey => '$x,$y';

  bool get isWalkable =>
      type == CellType.conveyor ||
      type == CellType.switchTile ||
      type == CellType.spawn ||
      type == CellType.exit ||
      type == CellType.painter ||
      type == CellType.portal ||
      type == CellType.buffer ||
      type == CellType.bridge;

  Map<String, dynamic> toJson() => {
        'x': x,
        'y': y,
        'type': type.name,
        'dir': dir.key,
        if (allowedDirs.isNotEmpty)
          'allowedDirs': allowedDirs.map((d) => d.key).toList(),
        if (containerId != null) 'containerId': containerId,
        if (paintColor != null) 'paintColor': paintColor!.key,
        if (portalId != null) 'portalId': portalId,
        if (isPortalOut) 'isPortalOut': true,
        if (label != null) 'label': label,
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
        paintColor: json['paintColor'] != null
            ? BallColor.fromKey(json['paintColor'] as String)
            : null,
        portalId: json['portalId'] as String?,
        isPortalOut: (json['isPortalOut'] as bool?) ?? false,
        label: json['label'] as String?,
      );
}
