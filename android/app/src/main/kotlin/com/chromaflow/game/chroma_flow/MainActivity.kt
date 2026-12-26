package com.chromaflow.game.chroma_flow

import android.content.Context
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.media.SoundPool
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val channelName = "com.chromaflow.game/native"

    private var soundPool: SoundPool? = null
    private val soundIds = HashMap<String, Int>()
    private var bgmPlayer: MediaPlayer? = null
    private var bgmVolume: Float = 0.28f

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        initAudio()

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "getFilesDir" -> {
                        result.success(filesDir.absolutePath)
                    }
                    "playSfx" -> {
                        val name = call.argument<String>("name") ?: ""
                        val volume = (call.argument<Double>("volume") ?: 0.85).toFloat()
                        playSfx(name, volume)
                        result.success(true)
                    }
                    "startBgm" -> {
                        val volume = (call.argument<Double>("volume") ?: 0.28).toFloat()
                        startBgm(volume)
                        result.success(true)
                    }
                    "stopBgm" -> {
                        stopBgm()
                        result.success(true)
                    }
                    "setBgmVolume" -> {
                        val volume = (call.argument<Double>("volume") ?: 0.28).toFloat()
                        bgmVolume = volume.coerceIn(0f, 1f)
                        try {
                            bgmPlayer?.setVolume(bgmVolume, bgmVolume)
                        } catch (_: Exception) {}
                        result.success(true)
                    }
                    "vibrate" -> {
                        val pattern = call.argument<String>("type") ?: "light"
                        triggerVibration(pattern)
                        result.success(true)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun initAudio() {
        try {
            val attrs = AudioAttributes.Builder()
                .setUsage(AudioAttributes.USAGE_GAME)
                .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                .build()
            soundPool = SoundPool.Builder()
                .setMaxStreams(6)
                .setAudioAttributes(attrs)
                .build()

            val sfxNames = listOf(
                "tap",
                "ball_move",
                "ball_enter",
                "switch_tap",
                "container_full",
                "level_complete",
                "star_reward",
                "error"
            )
            for (name in sfxNames) {
                try {
                    val afd = assets.openFd("flutter_assets/assets/audio/$name.wav")
                    soundIds[name] = soundPool?.load(afd, 1) ?: 0
                    afd.close()
                } catch (_: Exception) {
                    // Asset missing or unreadable — fail gracefully so game stays playable
                }
            }
        } catch (_: Exception) {
            soundPool = null
        }
    }

    private fun playSfx(name: String, volume: Float) {
        val id = soundIds[name] ?: return
        if (id == 0) return
        try {
            val v = volume.coerceIn(0f, 1f)
            soundPool?.play(id, v, v, 1, 0, 1.0f)
        } catch (_: Exception) {}
    }

    private fun startBgm(volume: Float) {
        bgmVolume = volume.coerceIn(0f, 1f)
        try {
            if (bgmPlayer == null) {
                val afd = assets.openFd("flutter_assets/assets/audio/bgm_loop.wav")
                bgmPlayer = MediaPlayer().apply {
                    setAudioAttributes(
                        AudioAttributes.Builder()
                            .setUsage(AudioAttributes.USAGE_GAME)
                            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
                            .build()
                    )
                    setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                    isLooping = true
                    setVolume(bgmVolume, bgmVolume)
                    prepare()
                }
                afd.close()
            }
            if (bgmPlayer?.isPlaying == false) {
                bgmPlayer?.start()
            }
        } catch (_: Exception) {
            // Game works seamlessly without audio
        }
    }

    private fun stopBgm() {
        try {
            if (bgmPlayer?.isPlaying == true) {
                bgmPlayer?.pause()
            }
        } catch (_: Exception) {}
    }

    private fun triggerVibration(type: String) {
        try {
            val vibrator: Vibrator? = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val vm = getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                vm?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
            if (vibrator == null || !vibrator.hasVibrator()) return

            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = when (type) {
                    "light" -> VibrationEffect.createOneShot(18, 90)
                    "medium" -> VibrationEffect.createOneShot(32, 160)
                    "success" -> VibrationEffect.createWaveform(longArrayOf(0, 28, 45, 42), intArrayOf(0, 140, 0, 200), -1)
                    "error" -> VibrationEffect.createWaveform(longArrayOf(0, 35, 35, 35), intArrayOf(0, 180, 0, 140), -1)
                    else -> VibrationEffect.createOneShot(18, 90)
                }
                vibrator.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                vibrator.vibrate(25)
            }
        } catch (_: Exception) {}
    }

    override fun onPause() {
        super.onPause()
        stopBgm()
    }

    override fun onDestroy() {
        super.onDestroy()
        try {
            soundPool?.release()
            soundPool = null
            bgmPlayer?.release()
            bgmPlayer = null
        } catch (_: Exception) {}
    }
}
