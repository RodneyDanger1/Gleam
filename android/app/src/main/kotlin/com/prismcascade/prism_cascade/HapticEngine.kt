package com.prismcascade.prism_cascade

import android.content.Context
import android.os.Build
import android.os.VibrationEffect
import android.os.Vibrator
import android.os.VibratorManager

enum class HapticPattern(val key: String, val priority: Int) {
    SELECT_TICK("selectTick", 1),
    PAWN_HOP("pawnHop", 1),
    COIN_TICK("coinTick", 1),
    DICE_CLATTER("diceClatter", 1),
    SWAP_SNAP("swapSnap", 2),
    INVALID_BUZZ("invalidBuzz", 2),
    PACK_TEAR("packTear", 2),
    MATCH_POP("matchPop", 3),
    HAMMER_BUILD("hammerBuild", 3),
    STAGE_CLEAR("stageClear", 4),
    MEGA_BOOM_WAVE("megaBoomWave", 4);

    companion object {
        fun fromKey(key: String): HapticPattern? = entries.firstOrNull { it.key == key }
    }
}

/**
 * Hardware-safe Android VibrationEffect engine protected by a 55ms Priority Arbiter
 * so rapid cascade chimes or coin bursts never saturate actuator queues.
 */
class HapticEngine(context: Context) {
    companion object {
        private const val MIN_INTERVAL_MS = 55L
    }

    @Volatile
    var enabled: Boolean = true

    @Volatile
    var strength: Int = 2 // 0 = Off, 1 = Light, 2 = Crisp

    private val lock = Any()
    private var lastFiredMs = 0L
    private var lastPriority = 0

    private val vibrator: Vibrator? = resolveVibrator(context.applicationContext)

    private fun resolveVibrator(appCtx: Context): Vibrator? {
        return try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val mgr = appCtx.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager
                mgr?.defaultVibrator
            } else {
                @Suppress("DEPRECATION")
                appCtx.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
            }
        } catch (_: Throwable) {
            null
        }
    }

    fun play(patternKey: String) {
        if (!enabled || strength <= 0) return
        val vib = vibrator ?: return
        val hasVib = try {
            vib.hasVibrator()
        } catch (_: Throwable) {
            false
        }
        if (!hasVib) return

        val pattern = HapticPattern.fromKey(patternKey) ?: return
        if (strength == 1 && pattern.priority <= 1) {
            // In Light mode, trim lightest UI hover ticks to avoid hand fatigue
            if (pattern == HapticPattern.COIN_TICK) return
        }
        val nowMs = System.currentTimeMillis()
        synchronized(lock) {
            val elapsed = nowMs - lastFiredMs
            if (elapsed < MIN_INTERVAL_MS && pattern.priority <= lastPriority) {
                return
            }
            lastFiredMs = nowMs
            lastPriority = pattern.priority
        }

        try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                val effect = buildEffectOreo(pattern) ?: return
                vib.vibrate(effect)
            } else {
                @Suppress("DEPRECATION")
                val dur = if (strength == 1) (legacyDurationMs(pattern) * 0.65).toLong().coerceAtLeast(8L) else legacyDurationMs(pattern)
                vib.vibrate(dur)
            }
        } catch (_: Throwable) {
            // Never let device OEM vibrator quirks crash gameplay
        }
    }

    private fun scaleAmp(raw: Int): Int {
        if (raw <= 0) return 0
        val factor = if (strength <= 1) 0.55 else 1.0
        return (raw * factor).toInt().coerceIn(1, 255)
    }

    private fun buildEffectOreo(pattern: HapticPattern): VibrationEffect? {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return null
        return when (pattern) {
            HapticPattern.SELECT_TICK -> VibrationEffect.createOneShot(12L, scaleAmp(55))
            HapticPattern.PAWN_HOP -> VibrationEffect.createOneShot(16L, scaleAmp(85))
            HapticPattern.COIN_TICK -> VibrationEffect.createOneShot(10L, scaleAmp(65))
            HapticPattern.DICE_CLATTER -> VibrationEffect.createWaveform(
                longArrayOf(0, 14, 24, 16),
                intArrayOf(0, scaleAmp(110), 0, scaleAmp(145)),
                -1
            )
            HapticPattern.SWAP_SNAP -> VibrationEffect.createOneShot(20L, scaleAmp(120))
            HapticPattern.INVALID_BUZZ -> VibrationEffect.createWaveform(
                longArrayOf(0, 26, 28, 34),
                intArrayOf(0, scaleAmp(130), 0, scaleAmp(160)),
                -1
            )
            HapticPattern.PACK_TEAR -> VibrationEffect.createWaveform(
                longArrayOf(0, 18, 20, 24, 18, 42),
                intArrayOf(0, scaleAmp(90), 0, scaleAmp(140), 0, scaleAmp(210)),
                -1
            )
            HapticPattern.MATCH_POP -> VibrationEffect.createOneShot(28L, scaleAmp(175))
            HapticPattern.HAMMER_BUILD -> VibrationEffect.createWaveform(
                longArrayOf(0, 38, 28, 22),
                intArrayOf(0, scaleAmp(240), 0, scaleAmp(120)),
                -1
            )
            HapticPattern.STAGE_CLEAR -> VibrationEffect.createWaveform(
                longArrayOf(0, 28, 36, 36, 40, 75),
                intArrayOf(0, scaleAmp(160), 0, scaleAmp(200), 0, scaleAmp(255)),
                -1
            )
            HapticPattern.MEGA_BOOM_WAVE -> VibrationEffect.createWaveform(
                longArrayOf(0, 55, 22, 38, 26, 24),
                intArrayOf(0, scaleAmp(255), 0, scaleAmp(190), 0, scaleAmp(110)),
                -1
            )
        }
    }

    private fun legacyDurationMs(pattern: HapticPattern): Long = when (pattern) {
        HapticPattern.SELECT_TICK, HapticPattern.COIN_TICK -> 12L
        HapticPattern.PAWN_HOP, HapticPattern.DICE_CLATTER -> 18L
        HapticPattern.SWAP_SNAP -> 20L
        HapticPattern.INVALID_BUZZ, HapticPattern.PACK_TEAR -> 35L
        HapticPattern.MATCH_POP, HapticPattern.HAMMER_BUILD -> 32L
        HapticPattern.STAGE_CLEAR, HapticPattern.MEGA_BOOM_WAVE -> 65L
    }
}
