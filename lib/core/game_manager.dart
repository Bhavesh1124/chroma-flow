import 'dart:async';

import 'package:flutter/foundation.dart';

import '../services/audio_manager.dart';
import '../services/monetization_config.dart';
import '../services/monetization_service.dart';
import '../services/save_manager.dart';
import '../services/theme_manager.dart';
import 'daily_puzzle.dart';
import 'hint_solver.dart';
import 'level_manager.dart';
import 'models/enums.dart';
import 'models/game_snapshot.dart';
import 'models/level_data.dart';
import 'sorting_machine.dart';

class BoardBurst {
  final int x;
  final int y;
  final BallColor color;
  final DateTime createdAt;

  BoardBurst({
    required this.x,
    required this.y,
    required this.color,
  }) : createdAt = DateTime.now();
}

class GameManager extends ChangeNotifier {
  final LevelManager levelManager;
  final SaveManager saveManager;
  final AudioManager audioManager;
  final MonetizationService monetization;

  SortingMachine? machine;
  GamePhase phase = GamePhase.playing;
  final List<GameSnapshot> _undoStack = [];
  HintAction? activeHint;
  String? statusBanner;
  int lastStarsEarned = 0;
  bool lastLevelAwardedHint = false;
  int winStreak = 0;
  int _lastRejectTimestamp = 0;
  FlowSpeed flowSpeed = FlowSpeed.normal;
  String? failReason;

  /// Active visual burst rings (paint splash, portal warp, bin full, switch tap).
  final List<BoardBurst> bursts = [];

  Timer? _tickTimer;

  /// Smooth animation tick counter incremented on every simulation step.
  int tickVersion = 0;

  /// Last completed container ID for pulse animation.
  String? pulseContainerId;

  GameManager({
    required this.levelManager,
    required this.saveManager,
    required this.audioManager,
    MonetizationService? monetization,
  }) : monetization = monetization ?? const OfflineStubMonetizationService();

  bool get isInitialized => levelManager.totalLevels > 0;
  AppThemeData get theme => ThemeManager.byId(saveManager.data.selectedThemeId);
  bool get canUndo => _undoStack.isNotEmpty;
  int get hintsRemaining => saveManager.data.hintsRemaining;
  int get totalStars => saveManager.data.totalStars;
  bool get hasResumableLevel => saveManager.data.activeSnapshot != null;

  ChallengeMode get challengeMode =>
      ChallengeMode.fromKey(saveManager.data.challengeMode);

  int? get moveLimit {
    final m = machine;
    if (m == null) return null;
    switch (challengeMode) {
      case ChallengeMode.normal:
        return null;
      case ChallengeMode.hard:
        return m.level.targetMoves + 3;
      case ChallengeMode.expert:
        return m.level.targetMoves + 1;
    }
  }

  int? get maxMistakes =>
      challengeMode == ChallengeMode.expert ? 3 : null;

  int? get movesRemaining {
    final lim = moveLimit;
    final m = machine;
    if (lim == null || m == null) return null;
    return (lim - m.moves).clamp(0, lim);
  }

  void cycleChallengeMode() {
    const order = ChallengeMode.values;
    final next = order[(challengeMode.index + 1) % order.length];
    saveManager.data.challengeMode = next.name;
    audioManager.playTap();
    saveManager.save();
    notifyListeners();
  }

  void cycleFlowSpeed() {
    const order = FlowSpeed.values;
    flowSpeed = order[(flowSpeed.index + 1) % order.length];
    audioManager.playTap();
    if (phase == GamePhase.playing) {
      _startTimer();
    }
    notifyListeners();
  }

  void stepOnce() {
    if (phase != GamePhase.playing) return;
    audioManager.playTap();
    _runTick();
  }

  String get lastRankTitle {
    if (lastStarsEarned >= 3) return 'PERFECT FLOW!';
    if (lastStarsEarned == 2) return 'GREAT SORT!';
    return 'CLEARED!';
  }

  bool isThemeUnlocked(AppThemeData t) {
    if (saveManager.data.allThemesUnlocked) return true;
    return saveManager.data.totalStars >= t.requiredStars;
  }

  Future<void> initialize() async {
    await levelManager.loadFromAssets();
    await saveManager.load();
    _applyAudioPrefs();
    await audioManager.syncBgm();
    notifyListeners();
  }

  void _applyAudioPrefs() {
    audioManager.sfxEnabled = saveManager.data.sfxEnabled;
    audioManager.musicEnabled = saveManager.data.musicEnabled;
    audioManager.vibrationEnabled = saveManager.data.vibrationEnabled;
  }

  void startLevel(int levelId, {bool restoreSaved = false}) {
    final level = levelManager.getLevelById(levelId) ??
        levelManager.getFirstOrFallback();
    _loadLevel(level, restoreSaved: restoreSaved);
  }

  void startDailyPuzzle({DateTime? date}) {
    final daily = DailyPuzzleGenerator.generateForDate(
      date ?? DateTime.now(),
      levelManager.levels,
    );
    _loadLevel(daily, restoreSaved: false);
  }

  void resumeSavedLevel() {
    final snap = saveManager.data.activeSnapshot;
    if (snap == null) {
      startLevel(saveManager.data.highestUnlockedLevel);
      return;
    }
    if (snap.isDaily && snap.dailyDateKey != null) {
      final parts = snap.dailyDateKey!.split('-').map(int.parse).toList();
      final date = DateTime(parts[0], parts[1], parts[2]);
      final daily =
          DailyPuzzleGenerator.generateForDate(date, levelManager.levels);
      _loadLevel(daily, explicitSnapshot: snap);
    } else {
      final level = levelManager.getLevelById(snap.levelId) ??
          levelManager.getFirstOrFallback();
      _loadLevel(level, explicitSnapshot: snap);
    }
  }

  void _loadLevel(
    LevelData level, {
    bool restoreSaved = false,
    GameSnapshot? explicitSnapshot,
  }) {
    _stopTimer();
    machine = SortingMachine(level);
    _undoStack.clear();
    bursts.clear();
    activeHint = null;
    statusBanner = null;
    pulseContainerId = null;
    lastStarsEarned = 0;
    lastLevelAwardedHint = false;
    phase = GamePhase.playing;

    if (explicitSnapshot != null) {
      machine!.restoreSnapshot(explicitSnapshot);
    } else if (restoreSaved &&
        saveManager.data.activeSnapshot != null &&
        saveManager.data.activeSnapshot!.levelId == level.id) {
      machine!.restoreSnapshot(saveManager.data.activeSnapshot!);
    }

    _startTimer();
    _persistSnapshot();
    notifyListeners();
  }

  void _startTimer() {
    _stopTimer();
    if (flowSpeed == FlowSpeed.step) return;
    final stepMs =
        saveManager.data.reducedAnimations ? 240 : flowSpeed.tickMs;
    _tickTimer = Timer.periodic(Duration(milliseconds: stepMs), (_) {
      if (phase != GamePhase.playing || machine == null) return;
      _runTick();
    });
  }

  void _stopTimer() {
    _tickTimer?.cancel();
    _tickTimer = null;
  }

  void _addBurst(int x, int y, BallColor? color) {
    final now = DateTime.now();
    bursts.removeWhere(
      (b) => now.difference(b.createdAt).inMilliseconds > 650,
    );
    bursts.add(BoardBurst(x: x, y: y, color: color ?? BallColor.blue));
  }

  void _runTick() {
    final m = machine;
    if (m == null) return;
    final events = m.step();
    if (events.isEmpty) return;

    tickVersion++;
    bool shouldPersist = false;
    for (final ev in events) {
      switch (ev.type) {
        case SimulationEventType.ballMoved:
          break;
        case SimulationEventType.ballEntered:
          _addBurst(ev.x, ev.y, ev.color);
          audioManager.playBallEnter();
          if (m.comboCount >= 2) {
            statusBanner = '${m.comboCount}x FLOW COMBO!';
          }
          shouldPersist = true;
          break;
        case SimulationEventType.ballPainted:
          _addBurst(ev.x, ev.y, ev.color);
          audioManager.playStarReward();
          statusBanner = 'Painted ${ev.color?.label ?? ''}!';
          shouldPersist = true;
          break;
        case SimulationEventType.ballTeleported:
          _addBurst(ev.x, ev.y, BallColor.purple);
          audioManager.playSwitch();
          shouldPersist = true;
          break;
        case SimulationEventType.ballParked:
          statusBanner = 'Parked! Tap Buffer Bay to release';
          audioManager.playTap();
          shouldPersist = true;
          break;
        case SimulationEventType.tileBroken:
          _addBurst(ev.x, ev.y, BallColor.blue);
          audioManager.playError();
          statusBanner = 'Glass Shattered!';
          shouldPersist = true;
          break;
        case SimulationEventType.keyCollected:
          _addBurst(ev.x, ev.y, BallColor.yellow);
          audioManager.playStarReward();
          statusBanner = '🔑 Golden Key! All bins unlocked!';
          shouldPersist = true;
          break;
        case SimulationEventType.switchesSwapped:
          _addBurst(ev.x, ev.y, BallColor.coral);
          audioManager.playSwitch();
          statusBanner = '⇄ Swapper flipped all switches!';
          shouldPersist = true;
          break;
        case SimulationEventType.containerFull:
          pulseContainerId = ev.containerId;
          _addBurst(ev.x, ev.y, ev.color);
          audioManager.playContainerFull();
          shouldPersist = true;
          break;
        case SimulationEventType.containerUnlocked:
          statusBanner = '${ev.color?.label ?? 'Bin'} UNLOCKED!';
          audioManager.playStarReward();
          shouldPersist = true;
          break;
        case SimulationEventType.ballThawed:
          _addBurst(ev.x, ev.y, ev.color);
          statusBanner = '${ev.color?.label ?? 'Ball'} THAWED!';
          audioManager.playStarReward();
          shouldPersist = true;
          break;
        case SimulationEventType.ballRejected:
          final now = DateTime.now().millisecondsSinceEpoch;
          if (now - _lastRejectTimestamp > 650) {
            _lastRejectTimestamp = now;
            audioManager.playError();
          }
          final maxM = maxMistakes;
          if (maxM != null && m.mistakes >= maxM) {
            failReason = 'Too many mistakes ($maxM/$maxM)!';
            phase = GamePhase.failed;
            _stopTimer();
            notifyListeners();
            return;
          }
          break;
        case SimulationEventType.levelJammed:
          phase = GamePhase.jammed;
          audioManager.playError();
          break;
        case SimulationEventType.levelFailed:
          phase = GamePhase.failed;
          _stopTimer();
          audioManager.playError();
          break;
        case SimulationEventType.levelWon:
          _handleLevelWon();
          return;
      }
    }

    if (shouldPersist) {
      _persistSnapshot();
    }
    notifyListeners();
  }

  /// Handles tapping either a Switch (rotates direction) or an occupied
  /// Buffer Bay (releases the parked ball).
  void tapTile(int x, int y) {
    final m = machine;
    if (m == null || phase != GamePhase.playing) return;
    final cell = m.conveyor.cellAt(x, y);
    if (cell == null) return;

    if (cell.type == CellType.buffer) {
      final before = m.takeSnapshot();
      final released = m.tapBuffer(x, y);
      if (!released) {
        if (m.ballAt(x, y) != null) {
          audioManager.playError();
          statusBanner = 'Path ahead is blocked!';
          notifyListeners();
        }
        return;
      }
      _undoStack.add(before);
      activeHint = null;
      statusBanner = null;
      _addBurst(x, y, m.ballAt(x, y)?.color ?? BallColor.mint);
      audioManager.playSwitch();
      _checkMoveLimit();
      if (phase == GamePhase.playing) _runTick();
      _persistSnapshot();
      notifyListeners();
      return;
    }

    tapSwitch(x, y);
  }

  void tapSwitch(int x, int y) {
    final m = machine;
    if (m == null || phase != GamePhase.playing) return;

    final before = m.takeSnapshot();
    final rotated = m.tapSwitch(x, y);
    if (!rotated) return;

    _undoStack.add(before);
    activeHint = null;
    statusBanner = null;
    _addBurst(x, y, BallColor.blue);
    audioManager.playSwitch();
    _checkMoveLimit();
    if (phase == GamePhase.playing) _runTick();
    _persistSnapshot();
    notifyListeners();
  }

  void _checkMoveLimit() {
    final lim = moveLimit;
    final m = machine;
    if (lim == null || m == null) return;
    if (m.moves > lim) {
      failReason = 'Out of moves ($lim limit in ${challengeMode.label} mode)!';
      phase = GamePhase.failed;
      _stopTimer();
      audioManager.playError();
    }
  }

  void undo() {
    final m = machine;
    if (m == null || _undoStack.isEmpty) return;
    if (phase != GamePhase.playing &&
        phase != GamePhase.jammed &&
        phase != GamePhase.failed) {
      return;
    }
    final prev = _undoStack.removeLast();
    m.restoreSnapshot(prev);
    phase = GamePhase.playing;
    failReason = null;
    activeHint = null;
    statusBanner = 'Undid last move';
    tickVersion++;
    audioManager.playTap();
    _startTimer();
    _persistSnapshot();
    notifyListeners();
  }

  void restartLevel() {
    final m = machine;
    if (m == null) return;
    _loadLevel(m.level);
    audioManager.playTap();
  }

  bool useHint() {
    final m = machine;
    if (m == null || phase != GamePhase.playing) return false;
    if (saveManager.data.hintsRemaining <= 0) {
      audioManager.playError();
      return false;
    }

    final hint = HintSolver.nextHint(m);
    if (hint == null) {
      statusBanner = 'Try Undo or Restart to free the path';
      notifyListeners();
      return true;
    }

    saveManager.data.hintsRemaining -= 1;
    activeHint = hint;
    statusBanner = hint.type == HintActionType.releaseBuffer
        ? 'Tap the highlighted Buffer Bay!'
        : 'Tap the highlighted Switch!';
    audioManager.playStarReward();
    saveManager.save();
    notifyListeners();
    return true;
  }

  Future<MonetizationResult> claimRewardedAdHint() async {
    final today = DailyPuzzleGenerator.formatDateKey(DateTime.now());
    if (saveManager.data.hintRewardDate != today) {
      saveManager.data.hintRewardDate = today;
      saveManager.data.hintRewardsToday = 0;
    }
    if (saveManager.data.hintRewardsToday >=
        MonetizationConfig.dailyRewardedHintCap) {
      return const MonetizationResult(
        success: false,
        message: 'Daily free ad-hint limit reached. Come back tomorrow!',
      );
    }

    final res = await monetization.showRewardedAd(RewardPlacement.hintRefill);
    if (res.success && res.hintsGranted > 0) {
      saveManager.data.hintsRemaining += res.hintsGranted;
      saveManager.data.hintRewardsToday += 1;
      await saveManager.save();
      audioManager.playStarReward();
      notifyListeners();
    }
    return res;
  }

  Future<MonetizationResult> purchaseProduct(StoreProduct product) async {
    final res = await monetization.purchaseProduct(product);
    if (res.success) {
      saveManager.data.purchasedSkus.add(product.sku);
      if (res.hintsGranted > 0) {
        saveManager.data.hintsRemaining += res.hintsGranted;
      }
      if (res.adsRemoved) saveManager.data.adsRemoved = true;
      if (res.themesUnlocked) saveManager.data.allThemesUnlocked = true;
      await saveManager.save();
      notifyListeners();
    }
    return res;
  }

  void pause() {
    if (phase == GamePhase.playing) {
      phase = GamePhase.paused;
      _stopTimer();
      _persistSnapshot();
      notifyListeners();
    }
  }

  void resume() {
    if (phase == GamePhase.paused) {
      phase = GamePhase.playing;
      _startTimer();
      notifyListeners();
    }
  }

  void exitToMenu() {
    _stopTimer();
    _persistSnapshot();
    notifyListeners();
  }

  void _handleLevelWon() {
    final m = machine;
    if (m == null) return;
    _stopTimer();
    phase = GamePhase.victory;
    lastStarsEarned = m.level.calculateStars(m.moves);
    if (lastStarsEarned >= 3) {
      winStreak++;
    } else {
      winStreak = 0;
    }
    lastLevelAwardedHint = saveManager.recordLevelCompletion(
      levelId: m.level.id,
      starsEarned: lastStarsEarned,
      movesUsed: m.moves,
      maxLevels: levelManager.totalLevels,
      isDaily: m.level.isDaily,
      dailyDateKey: m.level.dailyDateKey,
    );
    saveManager.save();
    audioManager.playLevelComplete();
    monetization.maybeShowInterstitial(
      InterstitialPlacement.levelComplete,
      adsRemoved: saveManager.data.adsRemoved,
      completedLevelCount: saveManager.data.completedLevelsSinceInterstitial,
    );
    notifyListeners();
  }

  void _persistSnapshot() {
    final m = machine;
    if (m == null || phase == GamePhase.victory) return;
    saveManager.data.activeSnapshot = m.takeSnapshot();
    saveManager.save();
  }

  void updateSettings({
    bool? sfx,
    bool? music,
    bool? vibration,
    bool? reducedAnimations,
    bool? colorBlindSymbols,
  }) {
    if (sfx != null) saveManager.data.sfxEnabled = sfx;
    if (music != null) saveManager.data.musicEnabled = music;
    if (vibration != null) saveManager.data.vibrationEnabled = vibration;
    if (reducedAnimations != null) {
      saveManager.data.reducedAnimations = reducedAnimations;
    }
    if (colorBlindSymbols != null) {
      saveManager.data.colorBlindSymbols = colorBlindSymbols;
    }
    _applyAudioPrefs();
    audioManager.syncBgm();
    saveManager.save();
    notifyListeners();
  }

  void selectTheme(String themeId) {
    final target = ThemeManager.byId(themeId);
    if (!isThemeUnlocked(target)) return;
    saveManager.data.selectedThemeId = themeId;
    audioManager.playTap();
    saveManager.save();
    notifyListeners();
  }

  void resetAllProgress() {
    _stopTimer();
    machine = null;
    _undoStack.clear();
    winStreak = 0;
    saveManager.resetProgress();
    saveManager.save();
    audioManager.playTap();
    notifyListeners();
  }

  @override
  void dispose() {
    _stopTimer();
    audioManager.stopBgm();
    super.dispose();
  }
}
