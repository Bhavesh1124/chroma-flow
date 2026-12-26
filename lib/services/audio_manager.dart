import 'package:flutter/services.dart';

class AudioManager {
  static const MethodChannel _channel =
      MethodChannel('com.chromaflow.game/native');

  bool sfxEnabled = true;
  bool musicEnabled = true;
  bool vibrationEnabled = true;

  Future<void> _invoke(String method, [Map<String, dynamic>? args]) async {
    try {
      await _channel.invokeMethod<dynamic>(method, args);
    } catch (_) {
      // Audio & haptics must never interrupt gameplay if unavailable
    }
  }

  Future<void> playTap() async {
    if (sfxEnabled) await _invoke('playSfx', {'name': 'tap', 'volume': 0.65});
    if (vibrationEnabled) await _invoke('vibrate', {'type': 'light'});
  }

  Future<void> playSwitch() async {
    if (sfxEnabled) {
      await _invoke('playSfx', {'name': 'switch_tap', 'volume': 0.78});
    }
    if (vibrationEnabled) await _invoke('vibrate', {'type': 'light'});
  }

  Future<void> playBallMove() async {
    if (sfxEnabled) {
      await _invoke('playSfx', {'name': 'ball_move', 'volume': 0.30});
    }
  }

  Future<void> playBallEnter() async {
    if (sfxEnabled) {
      await _invoke('playSfx', {'name': 'ball_enter', 'volume': 0.85});
    }
    if (vibrationEnabled) await _invoke('vibrate', {'type': 'light'});
  }

  Future<void> playContainerFull() async {
    if (sfxEnabled) {
      await _invoke('playSfx', {'name': 'container_full', 'volume': 0.90});
    }
    if (vibrationEnabled) await _invoke('vibrate', {'type': 'medium'});
  }

  Future<void> playStarReward() async {
    if (sfxEnabled) {
      await _invoke('playSfx', {'name': 'star_reward', 'volume': 0.82});
    }
  }

  Future<void> playLevelComplete() async {
    if (sfxEnabled) {
      await _invoke('playSfx', {'name': 'level_complete', 'volume': 0.95});
    }
    if (vibrationEnabled) await _invoke('vibrate', {'type': 'success'});
  }

  Future<void> playError() async {
    if (sfxEnabled) {
      await _invoke('playSfx', {'name': 'error', 'volume': 0.65});
    }
    if (vibrationEnabled) await _invoke('vibrate', {'type': 'error'});
  }

  Future<void> syncBgm() async {
    if (musicEnabled) {
      await _invoke('startBgm', {'volume': 0.24});
    } else {
      await _invoke('stopBgm');
    }
  }

  Future<void> stopBgm() async {
    await _invoke('stopBgm');
  }
}
