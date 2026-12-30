package com.prismcascade.prism_cascade

import android.content.Context
import android.graphics.Color
import android.os.Build
import android.os.Bundle
import android.view.WindowManager
import androidx.core.view.WindowCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val audioChannel = "com.prismcascade/audio"
    private val hapticsChannel = "com.prismcascade/haptics"
    private val storageChannel = "com.prismcascade/storage"
    private val shieldChannel = "com.prismcascade/shield"
    private val audioEngine = ProceduralAudioEngine()
    private lateinit var hapticEngine: HapticEngine
    private var safeModeActive = false
    private var audioStarted = false

    override fun onCreate(savedInstanceState: Bundle?) {
        applySafeModeIntentAction()
        val shieldPrefs = getSharedPreferences(GleamApplication.PREFS_NAME, Context.MODE_PRIVATE)
        safeModeActive = shieldPrefs.getBoolean(GleamApplication.KEY_SAFE_MODE, false)
        hapticEngine = HapticEngine(applicationContext)

        super.onCreate(savedInstanceState)
        try {
            WindowCompat.setDecorFitsSystemWindows(window, false)
            @Suppress("DEPRECATION")
            window.statusBarColor = Color.TRANSPARENT
            @Suppress("DEPRECATION")
            window.navigationBarColor = Color.TRANSPARENT
        } catch (_: Throwable) {
            // Edge-to-edge decoration failure must never block startup
        }

        if (!safeModeActive) {
            try {
                audioEngine.start(applicationContext)
                audioStarted = true
            } catch (_: Throwable) {
                audioStarted = false
            }
        }
    }

    private fun applySafeModeIntentAction() {
        try {
            val action = intent?.getStringExtra(GleamApplication.EXTRA_SAFE_MODE_ACTION)
                ?: return
            val shieldPrefs =
                getSharedPreferences(GleamApplication.PREFS_NAME, Context.MODE_PRIVATE)
            when (action) {
                "enable" -> shieldPrefs.edit()
                    .putBoolean(GleamApplication.KEY_SAFE_MODE, true)
                    .putInt(GleamApplication.KEY_BOOT_FAILURES, 0)
                    .commit()
                "clear" -> shieldPrefs.edit()
                    .putBoolean(GleamApplication.KEY_SAFE_MODE, false)
                    .putInt(GleamApplication.KEY_BOOT_FAILURES, 0)
                    .commit()
            }
        } catch (_: Throwable) {}
    }

    override fun onPause() {
        if (audioStarted) {
            try {
                audioEngine.pause()
            } catch (_: Throwable) {}
        }
        super.onPause()
    }

    override fun onResume() {
        super.onResume()
        if (audioStarted && !safeModeActive) {
            try {
                audioEngine.resume()
            } catch (_: Throwable) {}
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, audioChannel)
            .setMethodCallHandler { call, result ->
                try {
                    if (safeModeActive) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    when (call.method) {
                        "playSound" -> {
                            val type = call.argument<Any>("type") as? String
                            if (type.isNullOrEmpty()) {
                                result.error("INVALID_ARGS", "Missing or invalid 'type'", null)
                                return@setMethodCallHandler
                            }
                            val step = (call.argument<Any>("cascadeStep") as? Number)?.toInt() ?: 0
                            val rawPan = (call.argument<Any>("pan") as? Number)?.toDouble()
                            val safePan = if (rawPan != null && rawPan.isFinite()) {
                                rawPan.coerceIn(-0.85, 0.85)
                            } else {
                                null
                            }
                            audioEngine.playSound(type, step, safePan)
                            result.success(null)
                        }
                        "setConfig" -> {
                            val sfx = (call.argument<Any>("sfxEnabled") as? Boolean) ?: true
                            val ambient = (call.argument<Any>("ambientEnabled") as? Boolean) ?: false
                            val zen = (call.argument<Any>("zenMode") as? Boolean) ?: false
                            val rawIntensity =
                                (call.argument<Any>("intensity") as? Number)?.toDouble() ?: 0.0
                            val intensity = if (rawIntensity.isFinite()) {
                                rawIntensity.coerceIn(0.0, 1.0)
                            } else {
                                0.0
                            }
                            val sfxVol = (call.argument<Any>("sfxVolume") as? Number)?.toDouble()
                            val ambVol = (call.argument<Any>("ambientVolume") as? Number)?.toDouble()
                            audioEngine.updateConfig(
                                sfx,
                                ambient,
                                zen,
                                intensity,
                                sfxVol,
                                ambVol
                            )
                            result.success(null)
                        }
                        "setMusicState" -> {
                            val music = (call.argument<Any>("musicEnabled") as? Boolean) ?: true
                            val mode = (call.argument<Any>("mode") as? String) ?: "classic"
                            val rawIntensity =
                                (call.argument<Any>("intensity") as? Number)?.toDouble() ?: 0.0
                            val intensity = if (rawIntensity.isFinite()) {
                                rawIntensity.coerceIn(0.0, 1.0)
                            } else {
                                0.0
                            }
                            val speedMult =
                                ((call.argument<Any>("speedMultiplier") as? Number)?.toInt() ?: 1)
                                    .coerceIn(1, 10)
                            val rawThreat =
                                (call.argument<Any>("threatLevel") as? Number)?.toDouble() ?: 0.0
                            val threat = if (rawThreat.isFinite()) {
                                rawThreat.coerceIn(0.0, 1.0)
                            } else {
                                0.0
                            }
                            val menuDucked = (call.argument<Any>("menuDucked") as? Boolean) ?: false
                            val theme = (call.argument<Any>("theme") as? String) ?: "cosmicObsidian"
                            val musicVol = (call.argument<Any>("musicVolume") as? Number)?.toDouble()
                            audioEngine.updateMusicState(
                                musicEnabled = music,
                                mode = mode,
                                intensity = intensity,
                                speedMultiplier = speedMult,
                                threatLevel = threat,
                                menuDucked = menuDucked,
                                theme = theme,
                                musicVolume = musicVol
                            )
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Throwable) {
                    result.error("AUDIO_ERROR", e.message, null)
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, hapticsChannel)
            .setMethodCallHandler { call, result ->
                try {
                    if (safeModeActive) {
                        result.success(null)
                        return@setMethodCallHandler
                    }
                    when (call.method) {
                        "playHaptic" -> {
                            val pattern = call.argument<Any>("pattern") as? String
                            if (!pattern.isNullOrEmpty()) {
                                hapticEngine.play(pattern)
                            }
                            result.success(null)
                        }
                        "setEnabled" -> {
                            hapticEngine.enabled = (call.argument<Any>("enabled") as? Boolean) ?: true
                            val s = (call.argument<Any>("strength") as? Number)?.toInt()
                            if (s != null) {
                                hapticEngine.strength = s.coerceIn(0, 2)
                            }
                            result.success(null)
                        }
                        "setStrength" -> {
                            val s = (call.argument<Any>("strength") as? Number)?.toInt() ?: 2
                            hapticEngine.strength = s.coerceIn(0, 2)
                            hapticEngine.enabled = hapticEngine.strength > 0
                            result.success(null)
                        }
                        "setKeepScreenOn" -> {
                            val on = (call.argument<Any>("enabled") as? Boolean) ?: false
                            try {
                                if (on) {
                                    window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                } else {
                                    window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                                }
                            } catch (_: Throwable) {}
                            result.success(null)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Throwable) {
                    result.error("HAPTIC_ERROR", e.message, null)
                }
            }

        val prefs = getSharedPreferences("prism_cascade_prefs", Context.MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, storageChannel)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "getString" -> {
                            val key = call.argument<Any>("key") as? String
                            if (key.isNullOrEmpty()) {
                                result.error("INVALID_ARGS", "Missing or invalid 'key'", null)
                                return@setMethodCallHandler
                            }
                            result.success(prefs.getString(key, null))
                        }
                        "setString" -> {
                            val key = call.argument<Any>("key") as? String
                            val value = call.argument<Any>("value") as? String
                            if (key.isNullOrEmpty() || value == null) {
                                result.error("INVALID_ARGS", "Missing or invalid 'key'/'value'", null)
                                return@setMethodCallHandler
                            }
                            prefs.edit().putString(key, value).apply()
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Throwable) {
                    result.error("STORAGE_ERROR", e.message, null)
                }
            }

        val shieldPrefs = getSharedPreferences(GleamApplication.PREFS_NAME, Context.MODE_PRIVATE)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, shieldChannel)
            .setMethodCallHandler { call, result ->
                try {
                    when (call.method) {
                        "markFirstFrameRendered" -> {
                            shieldPrefs.edit()
                                .putInt(GleamApplication.KEY_BOOT_FAILURES, 0)
                                .apply()
                            result.success(true)
                        }
                        "isSafeMode" -> {
                            result.success(safeModeActive)
                        }
                        "setSafeMode" -> {
                            val enable = (call.argument<Any>("enabled") as? Boolean) ?: false
                            safeModeActive = enable
                            shieldPrefs.edit()
                                .putBoolean(GleamApplication.KEY_SAFE_MODE, enable)
                                .putInt(GleamApplication.KEY_BOOT_FAILURES, 0)
                                .apply()
                            if (enable) {
                                try {
                                    audioEngine.stop()
                                } catch (_: Throwable) {}
                                audioStarted = false
                            } else if (!audioStarted) {
                                try {
                                    audioEngine.start(applicationContext)
                                    audioStarted = true
                                } catch (_: Throwable) {}
                            }
                            result.success(true)
                        }
                        "getLastCrashReport" -> {
                            result.success(shieldPrefs.getString(GleamApplication.KEY_LAST_CRASH, null))
                        }
                        "clearLastCrashReport" -> {
                            shieldPrefs.edit()
                                .remove(GleamApplication.KEY_LAST_CRASH)
                                .remove(GleamApplication.KEY_LAST_CRASH_TIME)
                                .apply()
                            result.success(true)
                        }
                        else -> result.notImplemented()
                    }
                } catch (e: Throwable) {
                    result.error("SHIELD_ERROR", e.message, null)
                }
            }
    }

    override fun onDestroy() {
        try {
            if (audioStarted) {
                audioEngine.stop()
            }
        } catch (_: Throwable) {}
        super.onDestroy()
    }
}
