import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';

import '../core/models/game_snapshot.dart';
import 'monetization_config.dart';

class SaveData {
  int highestUnlockedLevel;
  Map<int, int> levelStars;
  Map<int, int> levelBestMoves;
  Set<String> dailyCompletedDates;
  Set<int> milestoneHintsClaimed;
  String selectedThemeId;

  // Settings
  bool sfxEnabled;
  bool musicEnabled;
  bool vibrationEnabled;
  bool reducedAnimations;
  bool colorBlindSymbols;
  String challengeMode; // 'normal' | 'hard' | 'expert'

  // Limited Hints & Monetization Entitlements
  int hintsRemaining;
  bool adsRemoved;
  bool allThemesUnlocked;
  Set<String> purchasedSkus;
  int hintRewardsToday;
  String hintRewardDate;
  int completedLevelsSinceInterstitial;

  // Offline mid-level resume snapshot
  GameSnapshot? activeSnapshot;

  SaveData({
    this.highestUnlockedLevel = 1,
    Map<int, int>? levelStars,
    Map<int, int>? levelBestMoves,
    Set<String>? dailyCompletedDates,
    Set<int>? milestoneHintsClaimed,
    this.selectedThemeId = 'pastel',
    this.sfxEnabled = true,
    this.musicEnabled = true,
    this.vibrationEnabled = true,
    this.reducedAnimations = false,
    this.colorBlindSymbols = false,
    this.challengeMode = 'normal',
    this.hintsRemaining = MonetizationConfig.starterHints,
    this.adsRemoved = false,
    this.allThemesUnlocked = false,
    Set<String>? purchasedSkus,
    this.hintRewardsToday = 0,
    this.hintRewardDate = '',
    this.completedLevelsSinceInterstitial = 0,
    this.activeSnapshot,
  })  : levelStars = levelStars ?? {},
        levelBestMoves = levelBestMoves ?? {},
        dailyCompletedDates = dailyCompletedDates ?? {},
        milestoneHintsClaimed = milestoneHintsClaimed ?? {},
        purchasedSkus = purchasedSkus ?? {};

  int get totalStars =>
      levelStars.values.fold<int>(0, (sum, s) => sum + s);

  int get completedLevelCount => levelStars.length;

  int starsForLevel(int levelId) => levelStars[levelId] ?? 0;

  int? bestMovesForLevel(int levelId) => levelBestMoves[levelId];

  bool isDailyCompleted(String dateKey) =>
      dailyCompletedDates.contains(dateKey);

  Map<String, dynamic> toJson() => {
        'version': 1,
        'highestUnlockedLevel': highestUnlockedLevel,
        'levelStars': levelStars.map((k, v) => MapEntry(k.toString(), v)),
        'levelBestMoves':
            levelBestMoves.map((k, v) => MapEntry(k.toString(), v)),
        'dailyCompletedDates': dailyCompletedDates.toList(),
        'milestoneHintsClaimed': milestoneHintsClaimed.toList(),
        'selectedThemeId': selectedThemeId,
        'sfxEnabled': sfxEnabled,
        'musicEnabled': musicEnabled,
        'vibrationEnabled': vibrationEnabled,
        'reducedAnimations': reducedAnimations,
        'colorBlindSymbols': colorBlindSymbols,
        'challengeMode': challengeMode,
        'hintsRemaining': hintsRemaining,
        'adsRemoved': adsRemoved,
        'allThemesUnlocked': allThemesUnlocked,
        'purchasedSkus': purchasedSkus.toList(),
        'hintRewardsToday': hintRewardsToday,
        'hintRewardDate': hintRewardDate,
        'completedLevelsSinceInterstitial': completedLevelsSinceInterstitial,
        if (activeSnapshot != null) 'activeSnapshot': activeSnapshot!.toJson(),
      };

  factory SaveData.fromJson(Map<String, dynamic> json) {
    final starsRaw = (json['levelStars'] as Map<String, dynamic>?) ?? {};
    final movesRaw = (json['levelBestMoves'] as Map<String, dynamic>?) ?? {};
    return SaveData(
      highestUnlockedLevel:
          (json['highestUnlockedLevel'] as num?)?.toInt() ?? 1,
      levelStars: starsRaw.map(
        (k, v) => MapEntry(int.parse(k), (v as num).toInt()),
      ),
      levelBestMoves: movesRaw.map(
        (k, v) => MapEntry(int.parse(k), (v as num).toInt()),
      ),
      dailyCompletedDates: ((json['dailyCompletedDates'] as List<dynamic>?) ?? [])
          .map((e) => e as String)
          .toSet(),
      milestoneHintsClaimed:
          ((json['milestoneHintsClaimed'] as List<dynamic>?) ?? [])
              .map((e) => (e as num).toInt())
              .toSet(),
      selectedThemeId: (json['selectedThemeId'] as String?) ?? 'pastel',
      sfxEnabled: (json['sfxEnabled'] as bool?) ?? true,
      musicEnabled: (json['musicEnabled'] as bool?) ?? true,
      vibrationEnabled: (json['vibrationEnabled'] as bool?) ?? true,
      reducedAnimations: (json['reducedAnimations'] as bool?) ?? false,
      colorBlindSymbols: (json['colorBlindSymbols'] as bool?) ?? false,
      challengeMode: (json['challengeMode'] as String?) ?? 'normal',
      hintsRemaining: (json['hintsRemaining'] as num?)?.toInt() ??
          MonetizationConfig.starterHints,
      adsRemoved: (json['adsRemoved'] as bool?) ?? false,
      allThemesUnlocked: (json['allThemesUnlocked'] as bool?) ?? false,
      purchasedSkus: ((json['purchasedSkus'] as List<dynamic>?) ?? [])
          .map((e) => e as String)
          .toSet(),
      hintRewardsToday: (json['hintRewardsToday'] as num?)?.toInt() ?? 0,
      hintRewardDate: (json['hintRewardDate'] as String?) ?? '',
      completedLevelsSinceInterstitial:
          (json['completedLevelsSinceInterstitial'] as num?)?.toInt() ?? 0,
      activeSnapshot: json['activeSnapshot'] != null
          ? GameSnapshot.fromJson(
              json['activeSnapshot'] as Map<String, dynamic>)
          : null,
    );
  }
}

class SaveManager {
  static const MethodChannel _channel =
      MethodChannel('com.chromaflow.game/native');
  static const String _fileName = 'chroma_flow_save.json';

  final String? overrideDirectory;
  SaveData data = SaveData();

  SaveManager({this.overrideDirectory});

  Future<File> _saveFile() async {
    String dirPath;
    if (overrideDirectory != null) {
      dirPath = overrideDirectory!;
    } else {
      try {
        final nativeDir = await _channel.invokeMethod<String>('getFilesDir');
        dirPath = nativeDir ?? Directory.systemTemp.path;
      } catch (_) {
        dirPath = Directory.systemTemp.path;
      }
    }
    return File('$dirPath/$_fileName');
  }

  Future<void> load() async {
    try {
      final file = await _saveFile();
      if (!await file.exists()) {
        data = SaveData();
        return;
      }
      final raw = await file.readAsString();
      if (raw.trim().isEmpty) {
        data = SaveData();
        return;
      }
      data = SaveData.fromJson(jsonDecode(raw) as Map<String, dynamic>);
    } catch (_) {
      data = SaveData();
    }
  }

  Future<void> save() async {
    try {
      final file = await _saveFile();
      await file.parent.create(recursive: true);
      final tmp = File('${file.path}.tmp');
      await tmp.writeAsString(jsonEncode(data.toJson()), flush: true);
      await tmp.rename(file.path);
    } catch (_) {
      // Never crash the app on transient storage errors
    }
  }

  /// Records a completed level. Never reduces previously earned stars.
  /// Returns true if a milestone bonus hint was awarded.
  bool recordLevelCompletion({
    required int levelId,
    required int starsEarned,
    required int movesUsed,
    required int maxLevels,
    required bool isDaily,
    String? dailyDateKey,
  }) {
    bool hintAwarded = false;
    if (isDaily && dailyDateKey != null) {
      if (data.dailyCompletedDates.add(dailyDateKey)) {
        data.hintsRemaining += 1;
        hintAwarded = true;
      }
    } else {
      final prevStars = data.levelStars[levelId] ?? 0;
      if (starsEarned > prevStars) {
        data.levelStars[levelId] = starsEarned;
      }
      final prevMoves = data.levelBestMoves[levelId];
      if (prevMoves == null || movesUsed < prevMoves) {
        data.levelBestMoves[levelId] = movesUsed;
      }
      final nextLevel = (levelId + 1).clamp(1, maxLevels);
      if (nextLevel > data.highestUnlockedLevel) {
        data.highestUnlockedLevel = nextLevel;
      }
      if (levelId % 5 == 0 && data.milestoneHintsClaimed.add(levelId)) {
        data.hintsRemaining += 1;
        hintAwarded = true;
      }
    }
    data.completedLevelsSinceInterstitial += 1;
    data.activeSnapshot = null;
    return hintAwarded;
  }

  void resetProgress({bool keepPurchases = true}) {
    final savedAds = keepPurchases ? data.adsRemoved : false;
    final savedThemes = keepPurchases ? data.allThemesUnlocked : false;
    final savedSkus =
        keepPurchases ? Set<String>.from(data.purchasedSkus) : <String>{};
    data = SaveData(
      sfxEnabled: data.sfxEnabled,
      musicEnabled: data.musicEnabled,
      vibrationEnabled: data.vibrationEnabled,
      reducedAnimations: data.reducedAnimations,
      colorBlindSymbols: data.colorBlindSymbols,
      adsRemoved: savedAds,
      allThemesUnlocked: savedThemes,
      purchasedSkus: savedSkus,
      hintsRemaining: MonetizationConfig.starterHints,
    );
  }
}
