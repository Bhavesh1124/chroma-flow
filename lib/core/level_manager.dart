import 'dart:convert';

import 'package:flutter/services.dart' show rootBundle;

import 'models/level_data.dart';

class LevelManager {
  List<LevelData> _levels = const [];

  List<LevelData> get levels => _levels;
  int get totalLevels => _levels.length;

  Future<void> loadFromAssets() async {
    final raw = await rootBundle.loadString('assets/levels/levels.json');
    loadFromJsonString(raw);
  }

  void loadFromJsonString(String raw) {
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final list = decoded['levels'] as List<dynamic>;
    _levels = list
        .map((item) => LevelData.fromJson(item as Map<String, dynamic>))
        .toList()
      ..sort((a, b) => a.id.compareTo(b.id));
  }

  LevelData? getLevelById(int id) {
    for (final l in _levels) {
      if (l.id == id) return l;
    }
    return null;
  }

  LevelData getFirstOrFallback() => _levels.first;

  /// Returns true when clearing [levelId] for the first time awards a bonus hint.
  /// Every 5-level band clear (5, 10, 15, 20, 25, 30) grants +1 free hint.
  static bool isMilestoneHintLevel(int levelId) => levelId > 0 && levelId % 5 == 0;
}
