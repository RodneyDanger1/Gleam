package com.prismcascade.prism_cascade

import android.content.Context
import android.media.AudioAttributes
import android.media.AudioFocusRequest
import android.media.AudioFormat
import android.media.AudioManager
import android.media.AudioTrack
import android.os.Build
import java.util.concurrent.locks.ReentrantLock
import kotlin.concurrent.thread
import kotlin.concurrent.withLock
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.exp
import kotlin.math.sin
import kotlin.random.Random

class ProceduralAudioEngine {

    private class VoiceSlot {
        var active: Boolean = false
        var phase: Double = 0.0
        var phase2: Double = 0.0
        var phase3: Double = 0.0
        var freq: Double = 0.0
        var freqEnd: Double = 0.0
        var durationSec: Double = 0.0
        var delaySec: Double = 0.0
        var elapsedSec: Double = 0.0
        var gain: Double = 0.0
        var pan: Double = 0.0 // -1.0 left .. +1.0 right
        var reverbSend: Double = 0.25
        var kind: VoiceKind = VoiceKind.CRYSTAL_CHIME
        var startSeq: Long = 0L
    }

    private enum class VoiceKind {
        CRYSTAL_CHIME,
        WHOOSH,
        WOOD_THUD,
        LAND_CLINK,
        EXPLOSION,
        ELECTRIC_ZAP,
        FANFARE_NOTE,
        FM_RHODES,
        SUB_BASS,
        HARP_PLUCK,
        MARIMBA_PLUCK,
        SINGING_BOWL,
        SYNTH_KICK,
        HIHAT,
        DICE_RATTLE,
        PAWN_HOP,
        HAMMER_BUILD,
        COIN_BURST,
        PACK_TEAR
    }

    companion object {
        private const val SAMPLE_RATE = 44100
        private const val BUFFER_SAMPLES = 512
        private const val MAX_POLYPHONY = 20
        private const val MAX_MUSIC_POLY = 12
        private const val MAX_PENDING_VOICES = 48
        private const val IDLE_TAIL_BUFFERS = 8
        private const val DUCK_GAIN = 0.25

        private const val REVERB_LEN_L = 1627
        private const val REVERB_LEN_R = 2333

        // Extended 12-step Lydian/Pentatonic chime ascension across 3 octaves
        private val PENTATONIC_SCALE = doubleArrayOf(
            523.25, 587.33, 659.25, 739.99, 783.99, 880.00,
            1046.50, 1174.66, 1318.51, 1479.98, 1567.98, 1760.00
        )

        // Mode chord roots & 4-note voicings in Hz (4 bars per mode)
        private val CLASSIC_CHORDS = arrayOf(
            doubleArrayOf(130.81, 261.63, 329.63, 392.00, 493.88, 587.33), // Cmaj9
            doubleArrayOf(110.00, 220.00, 261.63, 329.63, 392.00, 493.88), // Am9
            doubleArrayOf(87.31, 220.00, 261.63, 329.63, 392.00, 440.00),  // Fmaj9
            doubleArrayOf(98.00, 246.94, 293.66, 329.63, 392.00, 493.88)   // G6
        )

        private val BLITZ_BASS = doubleArrayOf(110.00, 110.00, 130.81, 98.00) // A2, A2, C3, G2
        private val BLITZ_PLUCKS = doubleArrayOf(440.00, 523.25, 659.25, 783.99, 880.00, 1046.50, 783.99, 659.25)

        private val ZEN_BOWLS = doubleArrayOf(196.00, 261.63, 293.66, 392.00, 440.00, 523.25)

        private val EXCAVATION_KALIMBA = doubleArrayOf(220.00, 261.63, 293.66, 329.63, 392.00, 440.00, 523.25, 587.33)

        private val ICE_CELESTA = doubleArrayOf(293.66, 349.23, 440.00, 523.25, 587.33, 698.46, 880.00, 698.46)

        private val LOUNGE_CHORDS = arrayOf(
            doubleArrayOf(146.83, 261.63, 329.63, 349.23, 440.00), // Dm9
            doubleArrayOf(98.00, 246.94, 311.13, 349.23, 440.00),  // G13
            doubleArrayOf(130.81, 246.94, 293.66, 329.63, 392.00), // Cmaj9
            doubleArrayOf(110.00, 261.63, 311.13, 392.00, 466.16)  // A7#9
        )
    }

    private val lifecycleLock = Any()
    private val pendingLock = Any()
    private val wakeLock = ReentrantLock()
    private val wakeCondition = wakeLock.newCondition()

    private val pendingVoices = Array(MAX_PENDING_VOICES) { VoiceSlot() }
    private val audioVoices = Array(MAX_POLYPHONY) { VoiceSlot() }
    private val musicVoices = Array(MAX_MUSIC_POLY) { VoiceSlot() }

    private val reverbBufL = DoubleArray(REVERB_LEN_L)
    private val reverbBufR = DoubleArray(REVERB_LEN_R)
    private var reverbIdxL = 0
    private var reverbIdxR = 0
    private var reverbLpL = 0.0
    private var reverbLpR = 0.0

    private var pendingHead = 0
    private var pendingTail = 0
    private var pendingCount = 0
    private var clearRequested = false
    private var voiceSeq = 0L
    private var musicSeq = 0L

    @Volatile
    private var running = false
    @Volatile
    private var appPaused = false
    @Volatile
    private var hasAudioFocus = true
    @Volatile
    private var duckFactor = 1.0
    @Volatile
    var sfxEnabled = true
    @Volatile
    var ambientEnabled = false
    @Volatile
    var zenMode = false
    @Volatile
    var ambientIntensity = 0.0
    @Volatile
    var sfxVolume = 0.85
    @Volatile
    var musicVolume = 0.75
    @Volatile
    var ambientVolume = 0.70

    @Volatile
    var musicEnabled = true
    @Volatile
    private var activeMode = "classic"
    @Volatile
    private var musicIntensity = 0.0
    @Volatile
    private var musicSpeedMult = 1
    @Volatile
    private var musicThreat = 0.0
    @Volatile
    private var menuDucked = false
    @Volatile
    private var audioTheme = "cosmicObsidian"

    // Ambient soundscape oscillator & pink noise states
    private var ambientPhase1 = 0.0
    private var ambientPhase2 = 0.0
    private var ambientPhase3 = 0.0
    private var ambientPhase4 = 0.0
    private var breathPhase = 0.0
    private var pinkB0 = 0.0
    private var pinkB1 = 0.0
    private var pinkB2 = 0.0
    private var warmLpL = 0.0
    private var warmLpR = 0.0
    private var menuLpBlend = 0.0

    // Sequencer timing accumulators (owned exclusively by synth thread)
    private var stepSampleAccum = 0.0
    private var musicStepIndex = 0
    private var activeMusicVoiceCount = 0
    @Volatile
    private var musicResetRequested = false
    @Volatile
    private var clearMusicRequested = false

    private var audioThread: Thread? = null
    private var audioTrack: AudioTrack? = null
    private var audioManager: AudioManager? = null
    private var appContext: Context? = null
    private var audioFocusRequest: Any? = null

    private val audioAttributes: AudioAttributes by lazy {
        AudioAttributes.Builder()
            .setUsage(AudioAttributes.USAGE_GAME)
            .setContentType(AudioAttributes.CONTENT_TYPE_MUSIC)
            .build()
    }

    private val focusListener = AudioManager.OnAudioFocusChangeListener { focusChange ->
        when (focusChange) {
            AudioManager.AUDIOFOCUS_GAIN -> {
                hasAudioFocus = true
                duckFactor = 1.0
                signalWake()
            }
            AudioManager.AUDIOFOCUS_LOSS,
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT -> {
                hasAudioFocus = false
                duckFactor = 1.0
                clearVoices()
                signalWake()
            }
            AudioManager.AUDIOFOCUS_LOSS_TRANSIENT_CAN_DUCK -> {
                hasAudioFocus = true
                duckFactor = DUCK_GAIN
            }
        }
    }

    private fun signalWake() {
        wakeLock.withLock {
            wakeCondition.signalAll()
        }
    }

    private fun clearVoices() {
        synchronized(pendingLock) {
            pendingHead = 0
            pendingTail = 0
            pendingCount = 0
            clearRequested = true
        }
    }

    private fun enqueueVoice(
        freq: Double,
        freqEnd: Double,
        durationSec: Double,
        gain: Double,
        kind: VoiceKind,
        delaySec: Double = 0.0,
        pan: Double = 0.0,
        reverbSend: Double = 0.25
    ) {
        synchronized(pendingLock) {
            if (pendingCount == MAX_PENDING_VOICES) {
                pendingHead = (pendingHead + 1) % MAX_PENDING_VOICES
                pendingCount--
            }
            val slot = pendingVoices[pendingTail]
            slot.active = true
            slot.phase = 0.0
            slot.phase2 = 0.0
            slot.phase3 = 0.0
            slot.freq = if (freq.isFinite() && freq > 0.0) freq else 440.0
            slot.freqEnd = if (freqEnd.isFinite() && freqEnd > 0.0) freqEnd else slot.freq
            slot.durationSec = if (durationSec.isFinite()) durationSec.coerceIn(0.008, 6.0) else 0.1
            slot.delaySec = if (delaySec.isFinite()) delaySec.coerceIn(0.0, 2.0) else 0.0
            slot.elapsedSec = 0.0
            slot.gain = if (gain.isFinite()) gain.coerceIn(0.0, 1.5) else 0.0
            slot.pan = if (pan.isFinite()) pan.coerceIn(-0.9, 0.9) else 0.0
            slot.reverbSend = if (reverbSend.isFinite()) reverbSend.coerceIn(0.0, 0.8) else 0.25
            slot.kind = kind
            slot.startSeq = ++voiceSeq
            pendingTail = (pendingTail + 1) % MAX_PENDING_VOICES
            pendingCount++
        }
    }

    private fun spawnMusicNote(
        freq: Double,
        durationSec: Double,
        gain: Double,
        kind: VoiceKind,
        pan: Double = 0.0,
        reverbSend: Double = 0.36
    ) {
        var targetIdx = -1
        var oldestIdx = 0
        var oldestSeq = Long.MAX_VALUE
        for (i in 0 until MAX_MUSIC_POLY) {
            val slot = musicVoices[i]
            if (!slot.active) {
                targetIdx = i
                break
            }
            if (slot.startSeq < oldestSeq) {
                oldestSeq = slot.startSeq
                oldestIdx = i
            }
        }
        val dst = if (targetIdx >= 0) {
            activeMusicVoiceCount++
            musicVoices[targetIdx]
        } else {
            musicVoices[oldestIdx]
        }
        dst.active = true
        dst.phase = 0.0
        dst.phase2 = 0.0
        dst.phase3 = 0.0
        dst.freq = freq
        dst.freqEnd = freq
        dst.durationSec = durationSec
        dst.delaySec = 0.0
        dst.elapsedSec = 0.0
        dst.gain = gain
        dst.pan = pan.coerceIn(-0.85, 0.85)
        dst.reverbSend = reverbSend
        dst.kind = kind
        dst.startSeq = ++musicSeq
    }

    private fun requestAudioFocus() {
        val am = audioManager
        if (am == null) {
            hasAudioFocus = true
            duckFactor = 1.0
            return
        }
        val res = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            val req = (audioFocusRequest as? AudioFocusRequest)
                ?: AudioFocusRequest.Builder(AudioManager.AUDIOFOCUS_GAIN)
                    .setAudioAttributes(audioAttributes)
                    .setAcceptsDelayedFocusGain(true)
                    .setOnAudioFocusChangeListener(focusListener)
                    .build()
                    .also { audioFocusRequest = it }
            am.requestAudioFocus(req)
        } else {
            @Suppress("DEPRECATION")
            am.requestAudioFocus(
                focusListener,
                AudioManager.STREAM_MUSIC,
                AudioManager.AUDIOFOCUS_GAIN
            )
        }
        hasAudioFocus = (res == AudioManager.AUDIOFOCUS_REQUEST_GRANTED)
        duckFactor = 1.0
    }

    private fun abandonAudioFocus() {
        val am = audioManager ?: return
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            (audioFocusRequest as? AudioFocusRequest)?.let { req ->
                am.abandonAudioFocusRequest(req)
            }
        } else {
            @Suppress("DEPRECATION")
            am.abandonAudioFocus(focusListener)
        }
    }

    private fun pauseAndFlushTrack(track: AudioTrack) {
        if (track.playState == AudioTrack.PLAYSTATE_PLAYING) {
            try {
                track.pause()
                track.flush()
            } catch (_: Exception) {}
        }
    }

    fun pause() {
        synchronized(lifecycleLock) {
            appPaused = true
            clearVoices()
            audioTrack?.let { pauseAndFlushTrack(it) }
            abandonAudioFocus()
            signalWake()
        }
    }

    fun resume() {
        var needsRestartContext: Context? = null
        synchronized(lifecycleLock) {
            appPaused = false
            if (running && audioTrack != null && (sfxEnabled || ambientEnabled || musicEnabled)) {
                requestAudioFocus()
            } else if (!running && (sfxEnabled || ambientEnabled || musicEnabled)) {
                needsRestartContext = appContext
            }
            signalWake()
        }
        val ctx = needsRestartContext
        if (ctx != null) {
            try {
                start(ctx)
            } catch (_: Throwable) {
            }
        }
    }

    fun updateConfig(
        sfxEnabled: Boolean,
        ambientEnabled: Boolean,
        zenMode: Boolean,
        intensity: Double,
        sfxVolume: Double? = null,
        ambientVolume: Double? = null
    ) {
        synchronized(lifecycleLock) {
            val wasAudioEnabled = this.sfxEnabled || this.ambientEnabled || this.musicEnabled
            this.sfxEnabled = sfxEnabled
            this.ambientEnabled = ambientEnabled
            this.zenMode = zenMode
            this.ambientIntensity = if (intensity.isFinite()) intensity.coerceIn(0.0, 1.0) else 0.0
            if (sfxVolume != null && sfxVolume.isFinite()) {
                this.sfxVolume = sfxVolume.coerceIn(0.0, 1.0)
            }
            if (ambientVolume != null && ambientVolume.isFinite()) {
                this.ambientVolume = ambientVolume.coerceIn(0.0, 1.0)
            }
            val isAudioEnabled = this.sfxEnabled || this.ambientEnabled || this.musicEnabled
            if (!sfxEnabled) {
                clearVoices()
            }
            syncAudioFocusLocked(wasAudioEnabled, isAudioEnabled)
            signalWake()
        }
    }

    fun updateMusicState(
        musicEnabled: Boolean,
        mode: String,
        intensity: Double,
        speedMultiplier: Int,
        threatLevel: Double,
        menuDucked: Boolean = false,
        theme: String = "cosmicObsidian",
        musicVolume: Double? = null
    ) {
        synchronized(lifecycleLock) {
            val wasAudioEnabled = this.sfxEnabled || this.ambientEnabled || this.musicEnabled
            val modeChanged = this.activeMode != mode
            this.musicEnabled = musicEnabled
            this.activeMode = mode
            this.musicIntensity = if (intensity.isFinite()) intensity.coerceIn(0.0, 1.0) else 0.0
            this.musicSpeedMult = speedMultiplier.coerceIn(1, 10)
            this.musicThreat = if (threatLevel.isFinite()) threatLevel.coerceIn(0.0, 1.0) else 0.0
            this.menuDucked = menuDucked
            this.audioTheme = theme
            if (musicVolume != null && musicVolume.isFinite()) {
                this.musicVolume = musicVolume.coerceIn(0.0, 1.0)
            }
            if (modeChanged || !musicEnabled) {
                if (!musicEnabled) {
                    clearMusicRequested = true
                } else {
                    musicResetRequested = true
                }
            }
            val isAudioEnabled = this.sfxEnabled || this.ambientEnabled || this.musicEnabled
            syncAudioFocusLocked(wasAudioEnabled, isAudioEnabled)
            signalWake()
        }
    }

    private fun syncAudioFocusLocked(wasAudioEnabled: Boolean, isAudioEnabled: Boolean) {
        if (wasAudioEnabled && !isAudioEnabled) {
            abandonAudioFocus()
            hasAudioFocus = false
            duckFactor = 1.0
        } else if (!wasAudioEnabled && isAudioEnabled && running && !appPaused) {
            requestAudioFocus()
        }
    }

    fun start(context: Context) {
        synchronized(lifecycleLock) {
            appContext = context.applicationContext
            if (audioThread?.isAlive == true && running && audioTrack != null) {
                return
            }
            if (audioThread != null || audioTrack != null) {
                stopLocked()
            }

            audioManager = context.applicationContext
                .getSystemService(Context.AUDIO_SERVICE) as? AudioManager

            val minBuf = AudioTrack.getMinBufferSize(
                SAMPLE_RATE,
                AudioFormat.CHANNEL_OUT_STEREO,
                AudioFormat.ENCODING_PCM_16BIT
            )
            val safeMinBuf = if (minBuf > 0) minBuf else BUFFER_SAMPLES * 8
            val byteBufSize = maxOf(safeMinBuf, BUFFER_SAMPLES * 8)

            val format = AudioFormat.Builder()
                .setSampleRate(SAMPLE_RATE)
                .setChannelMask(AudioFormat.CHANNEL_OUT_STEREO)
                .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                .build()

            val track = try {
                AudioTrack.Builder()
                    .setAudioAttributes(audioAttributes)
                    .setAudioFormat(format)
                    .setBufferSizeInBytes(byteBufSize)
                    .setTransferMode(AudioTrack.MODE_STREAM)
                    .build()
            } catch (_: Throwable) {
                null
            }

            if (track == null || track.state != AudioTrack.STATE_INITIALIZED) {
                try {
                    track?.release()
                } catch (_: Exception) {}
                audioTrack = null
                running = false
                return
            }

            try {
                track.play()
                track.pause()
                track.flush()
            } catch (_: Throwable) {
                try {
                    track.release()
                } catch (_: Exception) {}
                audioTrack = null
                running = false
                return
            }

            clearVoices()
            for (i in 0 until MAX_POLYPHONY) audioVoices[i].active = false
            for (i in 0 until MAX_MUSIC_POLY) musicVoices[i].active = false
            activeMusicVoiceCount = 0
            reverbBufL.fill(0.0)
            reverbBufR.fill(0.0)
            reverbIdxL = 0
            reverbIdxR = 0
            reverbLpL = 0.0
            reverbLpR = 0.0
            ambientPhase1 = 0.0
            ambientPhase2 = 0.0
            ambientPhase3 = 0.0
            ambientPhase4 = 0.0
            breathPhase = 0.0
            pinkB0 = 0.0
            pinkB1 = 0.0
            pinkB2 = 0.0
            warmLpL = 0.0
            warmLpR = 0.0
            stepSampleAccum = 0.0
            musicStepIndex = 0

            appPaused = false
            duckFactor = 1.0
            running = true
            audioTrack = track

            if (sfxEnabled || ambientEnabled || musicEnabled) {
                requestAudioFocus()
            } else {
                hasAudioFocus = audioManager == null
            }

            audioThread = thread(isDaemon = true, name = "PrismAudioSynth") {
                runSynthLoop(track)
            }
        }
    }

    private fun advanceMusicSequencer() {
        val step = musicStepIndex
        musicStepIndex = (musicStepIndex + 1) % 64
        val bar = (step / 16) % 4
        val beatStep = step % 16

        when (activeMode) {
            "blitz" -> {
                // Hyperdrive Prism: 128 BPM tight bass + sparkling plucks + punchy kick & hats
                val root = BLITZ_BASS[bar]
                if (beatStep % 4 == 0) {
                    spawnMusicNote(root * 0.5, 0.14, 0.18, VoiceKind.SYNTH_KICK, pan = 0.0, reverbSend = 0.05)
                }
                if (beatStep % 2 == 1) {
                    val hatGain = if (musicSpeedMult >= 3) 0.045 else 0.025
                    spawnMusicNote(6000.0, 0.045, hatGain, VoiceKind.HIHAT, pan = 0.18, reverbSend = 0.18)
                }
                if (beatStep % 2 == 0) {
                    spawnMusicNote(root, 0.16, 0.12, VoiceKind.SUB_BASS, pan = -0.06, reverbSend = 0.06)
                }
                if (beatStep % 2 == 0 || musicSpeedMult >= 3) {
                    val note = BLITZ_PLUCKS[(step + bar * 2) % BLITZ_PLUCKS.size]
                    val pan = ((step % 5) - 2) * 0.22
                    spawnMusicNote(note, 0.22, 0.08 + 0.03 * musicIntensity, VoiceKind.HARP_PLUCK, pan = pan, reverbSend = 0.35)
                }
                if (musicThreat > 0.5 && beatStep % 4 == 2) {
                    spawnMusicNote(1318.51, 0.09, 0.065, VoiceKind.CRYSTAL_CHIME, pan = -0.25, reverbSend = 0.25)
                }
            }
            "zen" -> {
                // Sanctuary Singing Bowls: meditative slow breath & bronze bowls
                if (beatStep == 0) {
                    val bowl = ZEN_BOWLS[bar % ZEN_BOWLS.size]
                    spawnMusicNote(bowl, 2.80, 0.12, VoiceKind.SINGING_BOWL, pan = if (bar % 2 == 0) -0.28 else 0.28, reverbSend = 0.55)
                    spawnMusicNote(bowl * 0.5, 3.20, 0.09, VoiceKind.SUB_BASS, pan = 0.0, reverbSend = 0.35)
                }
                if (beatStep == 8 && (bar == 1 || bar == 3)) {
                    val bowlHigh = ZEN_BOWLS[(bar + 3) % ZEN_BOWLS.size]
                    spawnMusicNote(bowlHigh, 2.40, 0.075, VoiceKind.SINGING_BOWL, pan = 0.35, reverbSend = 0.60)
                }
            }
            "excavation" -> {
                // Subterranean Kalimba: woody syncopated marimba + deep cavern sub
                val chord = CLASSIC_CHORDS[(bar + 1) % CLASSIC_CHORDS.size]
                if (beatStep == 0) {
                    spawnMusicNote(chord[0], 1.60, 0.11, VoiceKind.SUB_BASS, pan = 0.0, reverbSend = 0.25)
                }
                if (beatStep == 0 || beatStep == 3 || beatStep == 6 || beatStep == 10 || beatStep == 12) {
                    val note = EXCAVATION_KALIMBA[(step + bar) % EXCAVATION_KALIMBA.size]
                    val pan = if (beatStep % 2 == 0) -0.30 else 0.30
                    spawnMusicNote(note, 0.38, 0.095, VoiceKind.MARIMBA_PLUCK, pan = pan, reverbSend = 0.38)
                }
                if (beatStep == 14 && musicIntensity > 0.35) {
                    spawnMusicNote(chord[4] * 1.5, 0.45, 0.06, VoiceKind.CRYSTAL_CHIME, pan = 0.42, reverbSend = 0.52)
                }
            }
            "iceDefense" -> {
                // Glacier Celesta: crystalline D-minor ostinato + rising tension
                val note = ICE_CELESTA[step % ICE_CELESTA.size]
                if (beatStep == 0) {
                    val bassFreq = if (bar % 2 == 0) 73.42 else 65.41 // D2 / C2
                    spawnMusicNote(bassFreq, 1.35, 0.12, VoiceKind.SUB_BASS, pan = 0.0, reverbSend = 0.22)
                }
                if (beatStep % 2 == 0) {
                    spawnMusicNote(note, 0.42, 0.08, VoiceKind.HARP_PLUCK, pan = ((step % 4) - 1.5) * 0.22, reverbSend = 0.48)
                }
                if (musicThreat > 0.4 && beatStep % 4 == 0) {
                    spawnMusicNote(146.83, 0.18, 0.09 * musicThreat, VoiceKind.SYNTH_KICK, pan = 0.0, reverbSend = 0.12)
                }
            }
            "cardMatch" -> {
                // Velvet Vault Lounge: warm jazzy Rhodes chords + mellow walking bass
                val chord = LOUNGE_CHORDS[bar]
                if (beatStep == 0 || beatStep == 6) {
                    val gain = if (beatStep == 0) 0.09 else 0.065
                    for (n in 1 until chord.size) {
                        spawnMusicNote(chord[n], 0.95, gain * 0.55, VoiceKind.FM_RHODES, pan = (n - 2.5) * 0.16, reverbSend = 0.35)
                    }
                }
                if (beatStep % 4 == 0) {
                    val walk = chord[0] * (if (beatStep == 8) 1.25 else if (beatStep == 12) 1.5 else 1.0)
                    spawnMusicNote(walk, 0.45, 0.11, VoiceKind.SUB_BASS, pan = -0.05, reverbSend = 0.10)
                }
                if (beatStep % 4 == 2) {
                    spawnMusicNote(5000.0, 0.06, 0.025, VoiceKind.HIHAT, pan = 0.22, reverbSend = 0.22)
                }
            }
            else -> {
                // "Astral Nocturne": warm evolving pad adapted to equipped board theme
                val chord = CLASSIC_CHORDS[bar]
                val padKind = when (audioTheme) {
                    "frostspire" -> VoiceKind.SINGING_BOWL
                    "jadeTemple" -> VoiceKind.MARIMBA_PLUCK
                    "neonPrism" -> VoiceKind.HARP_PLUCK
                    else -> VoiceKind.FM_RHODES
                }
                if (beatStep == 0) {
                    spawnMusicNote(chord[0], 1.85, 0.11, VoiceKind.SUB_BASS, pan = 0.0, reverbSend = 0.18)
                    for (n in 1..4) {
                        spawnMusicNote(chord[n], 1.65, 0.052, padKind, pan = (n - 2.5) * 0.20, reverbSend = 0.42)
                    }
                }
                if (beatStep % 2 == 0 && (beatStep != 0 || musicIntensity > 0.35)) {
                    val arpIdx = (beatStep / 2 + bar) % chord.size
                    val arpFreq = chord[arpIdx] * (if (musicIntensity >= 0.7) 2.0 else 1.0)
                    val pan = ((step % 5) - 2) * 0.22
                    spawnMusicNote(arpFreq, 0.55, 0.055 + 0.025 * musicIntensity, VoiceKind.HARP_PLUCK, pan = pan, reverbSend = 0.52)
                }
                if (musicThreat > 0.55 && beatStep % 2 == 1) {
                    spawnMusicNote(6200.0, 0.04, 0.022 * musicThreat, VoiceKind.HIHAT, pan = -0.18, reverbSend = 0.15)
                }
            }
        }
    }

    private fun renderVoiceSample(v: VoiceSlot, dt: Double, rng: Random): Double {
        if (v.delaySec > 0.0) {
            v.delaySec -= dt
            return 0.0
        }
        v.elapsedSec += dt
        if (v.elapsedSec >= v.durationSec) {
            v.active = false
            return 0.0
        }
        val dur = if (v.durationSec > 0.0) v.durationSec else 0.01
        val progress = (v.elapsedSec / dur).coerceIn(0.0, 1.0)
        val curFreq = v.freq + (v.freqEnd - v.freq) * progress
        v.phase = (v.phase + dt * curFreq) % 2.0
        v.phase2 = (v.phase2 + dt * curFreq * 2.41) % 2.0
        v.phase3 = (v.phase3 + dt * curFreq * 3.97) % 2.0

        val env = when (v.kind) {
            VoiceKind.CRYSTAL_CHIME -> {
                val atk = (v.elapsedSec / 0.004).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 7.8)
                atk * dec * (sin(2.0 * PI * v.phase) * 0.65 +
                    sin(2.0 * PI * v.phase2) * 0.24 +
                    sin(2.0 * PI * v.phase3) * 0.11)
            }
            VoiceKind.WHOOSH -> {
                val bellEnv = sin(PI * progress) * 0.72
                val noise = (rng.nextDouble() * 2.0 - 1.0) * 0.36
                (sin(2.0 * PI * v.phase) * 0.42 + noise) * bellEnv
            }
            VoiceKind.WOOD_THUD -> {
                val dec = exp(-v.elapsedSec * 20.0)
                (sin(2.0 * PI * v.phase) * 0.78 + sin(2.0 * PI * v.phase2) * 0.22) * dec
            }
            VoiceKind.LAND_CLINK -> {
                val dec = exp(-v.elapsedSec * 34.0)
                (sin(2.0 * PI * v.phase) * 0.68 + sin(2.0 * PI * v.phase2) * 0.32) * dec
            }
            VoiceKind.EXPLOSION -> {
                val dec = exp(-v.elapsedSec * 5.2)
                val sub = sin(2.0 * PI * v.phase) * 0.72
                val crackle = (rng.nextDouble() * 2.0 - 1.0) * 0.42 * exp(-v.elapsedSec * 8.5)
                (sub + crackle) * dec
            }
            VoiceKind.ELECTRIC_ZAP -> {
                val dec = exp(-v.elapsedSec * 6.0)
                val fm = sin(2.0 * PI * v.phase + 2.4 * sin(2.0 * PI * v.phase2))
                fm * dec
            }
            VoiceKind.FANFARE_NOTE -> {
                val atk = (v.elapsedSec / 0.012).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 3.8) * (1.0 - progress * 0.4)
                atk * dec * (sin(2.0 * PI * v.phase) * 0.68 +
                    sin(2.0 * PI * v.phase * 1.5) * 0.22 +
                    sin(2.0 * PI * v.phase * 2.0) * 0.10)
            }
            VoiceKind.FM_RHODES -> {
                val atk = (v.elapsedSec / 0.016).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 2.2) * (1.0 - progress * 0.25)
                val modIdx = 1.15 * exp(-v.elapsedSec * 4.5)
                atk * dec * sin(2.0 * PI * v.phase + modIdx * sin(2.0 * PI * v.phase * 2.0))
            }
            VoiceKind.SUB_BASS -> {
                val atk = (v.elapsedSec / 0.018).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 2.0) * (1.0 - progress * 0.3)
                atk * dec * (sin(2.0 * PI * v.phase) * 0.85 + sin(2.0 * PI * v.phase * 2.0) * 0.15)
            }
            VoiceKind.HARP_PLUCK -> {
                val atk = (v.elapsedSec / 0.005).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 5.2)
                atk * dec * (sin(2.0 * PI * v.phase) * 0.72 + sin(2.0 * PI * v.phase * 2.0) * 0.28)
            }
            VoiceKind.MARIMBA_PLUCK -> {
                val atk = (v.elapsedSec / 0.004).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 7.5)
                atk * dec * (sin(2.0 * PI * v.phase) * 0.82 +
                    sin(2.0 * PI * v.phase * 3.98) * 0.18 * exp(-v.elapsedSec * 22.0))
            }
            VoiceKind.SINGING_BOWL -> {
                val atk = (v.elapsedSec / 0.09).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 0.95) * (1.0 - progress * 0.2)
                atk * dec * (sin(2.0 * PI * v.phase) * 0.62 +
                    sin(2.0 * PI * v.phase * 2.756) * 0.26 +
                    sin(2.0 * PI * v.phase * 5.404) * 0.12)
            }
            VoiceKind.SYNTH_KICK -> {
                val pitchDrop = v.freq * (1.0 + 2.6 * exp(-v.elapsedSec * 36.0))
                val kPhase = (v.elapsedSec * pitchDrop)
                val dec = exp(-v.elapsedSec * 14.0)
                sin(2.0 * PI * kPhase) * dec
            }
            VoiceKind.HIHAT -> {
                val dec = exp(-v.elapsedSec * 48.0)
                (rng.nextDouble() * 2.0 - 1.0) * dec
            }
            VoiceKind.DICE_RATTLE -> {
                val dec = exp(-v.elapsedSec * 42.0)
                val knock = sin(2.0 * PI * v.phase) * 0.65 + sin(2.0 * PI * v.phase2 * 1.37) * 0.35
                (knock + (rng.nextDouble() * 2.0 - 1.0) * 0.25) * dec
            }
            VoiceKind.PAWN_HOP -> {
                val dec = exp(-v.elapsedSec * 18.0)
                (sin(2.0 * PI * v.phase) * 0.78 + sin(2.0 * PI * v.phase2) * 0.22) * dec
            }
            VoiceKind.HAMMER_BUILD -> {
                val anvilDec = exp(-v.elapsedSec * 6.5)
                val thudDec = exp(-v.elapsedSec * 24.0)
                val ring = sin(2.0 * PI * v.phase) * 0.55 + sin(2.0 * PI * v.phase3) * 0.25
                ring * anvilDec + sin(2.0 * PI * v.phase * 0.25) * 0.48 * thudDec
            }
            VoiceKind.COIN_BURST -> {
                val atk = (v.elapsedSec / 0.002).coerceIn(0.0, 1.0)
                val dec = exp(-v.elapsedSec * 14.0)
                atk * dec * (sin(2.0 * PI * v.phase) * 0.6 + sin(2.0 * PI * v.phase * 2.5) * 0.4)
            }
            VoiceKind.PACK_TEAR -> {
                val bell = sin(PI * progress)
                val crinkle = (rng.nextDouble() * 2.0 - 1.0) * 0.65
                (crinkle + sin(2.0 * PI * v.phase) * 0.35) * bell
            }
        }
        return env * v.gain
    }

    private fun runSynthLoop(track: AudioTrack) {
        val pcm = ShortArray(BUFFER_SAMPLES * 2) // Stereo interleaved L/R
        val dt = 1.0 / SAMPLE_RATE
        val rng = Random(42)
        var activeVoiceCount = 0
        var tailBuffersRemaining = 0

        try {
            while (running) {
                synchronized(pendingLock) {
                    if (clearRequested) {
                        for (i in 0 until MAX_POLYPHONY) {
                            audioVoices[i].active = false
                        }
                        activeVoiceCount = 0
                        clearRequested = false
                    }
                    if (clearMusicRequested) {
                        for (i in 0 until MAX_MUSIC_POLY) {
                            musicVoices[i].active = false
                        }
                        activeMusicVoiceCount = 0
                        clearMusicRequested = false
                    }
                    if (musicResetRequested) {
                        musicStepIndex = 0
                        stepSampleAccum = 0.0
                        musicResetRequested = false
                    }
                    while (pendingCount > 0) {
                        val src = pendingVoices[pendingHead]
                        pendingHead = (pendingHead + 1) % MAX_PENDING_VOICES
                        pendingCount--

                        var targetIdx = -1
                        var oldestIdx = 0
                        var oldestSeq = Long.MAX_VALUE
                        for (i in 0 until MAX_POLYPHONY) {
                            val slot = audioVoices[i]
                            if (!slot.active) {
                                targetIdx = i
                                break
                            }
                            if (slot.startSeq < oldestSeq) {
                                oldestSeq = slot.startSeq
                                oldestIdx = i
                            }
                        }
                        val dst = if (targetIdx >= 0) {
                            activeVoiceCount++
                            audioVoices[targetIdx]
                        } else {
                            audioVoices[oldestIdx]
                        }
                        dst.active = true
                        dst.phase = 0.0
                        dst.phase2 = 0.0
                        dst.phase3 = 0.0
                        dst.freq = src.freq
                        dst.freqEnd = src.freqEnd
                        dst.durationSec = src.durationSec
                        dst.delaySec = src.delaySec
                        dst.elapsedSec = 0.0
                        dst.gain = src.gain
                        dst.pan = src.pan
                        dst.reverbSend = src.reverbSend
                        dst.kind = src.kind
                        dst.startSeq = src.startSeq
                    }
                }

                if (!running) break

                if (appPaused || !hasAudioFocus) {
                    pauseAndFlushTrack(track)
                    tailBuffersRemaining = 0
                    wakeLock.withLock {
                        while (running && (appPaused || !hasAudioFocus)) {
                            try {
                                wakeCondition.await()
                            } catch (_: InterruptedException) {
                                return
                            }
                        }
                    }
                    continue
                }

                val hasActiveWork = activeVoiceCount > 0 ||
                    activeMusicVoiceCount > 0 ||
                    ambientEnabled ||
                    musicEnabled

                if (!hasActiveWork) {
                    if (tailBuffersRemaining > 0) {
                        tailBuffersRemaining--
                        pcm.fill(0)
                        val written = try {
                            track.write(pcm, 0, pcm.size)
                        } catch (_: Exception) {
                            break
                        }
                        if (written < 0) break
                        continue
                    }
                    pauseAndFlushTrack(track)
                    wakeLock.withLock {
                        while (running && !appPaused && hasAudioFocus && !ambientEnabled && !musicEnabled) {
                            val hasPending = synchronized(pendingLock) { pendingCount > 0 }
                            if (hasPending) break
                            try {
                                wakeCondition.await()
                            } catch (_: InterruptedException) {
                                return
                            }
                        }
                    }
                    continue
                }

                tailBuffersRemaining = if (ambientEnabled || musicEnabled) 0 else IDLE_TAIL_BUFFERS
                if (track.playState != AudioTrack.PLAYSTATE_PLAYING) {
                    try {
                        track.play()
                    } catch (_: Exception) {
                        break
                    }
                }

                val bpm = when (activeMode) {
                    "blitz" -> 128.0 + (musicSpeedMult - 1) * 1.5
                    "zen" -> 64.0
                    "excavation" -> 96.0
                    "iceDefense" -> 108.0 + musicThreat * 10.0
                    "cardMatch" -> 92.0
                    else -> 84.0
                }
                val samplesPerSixteenth = (60.0 / bpm / 4.0) * SAMPLE_RATE

                for (i in 0 until BUFFER_SAMPLES) {
                    if (musicEnabled) {
                        stepSampleAccum += 1.0
                        if (stepSampleAccum >= samplesPerSixteenth) {
                            stepSampleAccum -= samplesPerSixteenth
                            advanceMusicSequencer()
                        }
                    }

                    var dryL = 0.0
                    var dryR = 0.0
                    var revSendL = 0.0
                    var revSendR = 0.0

                    // 1. Stereo Ambient Pad + Pink-Filtered Breeze / Rain Texture
                    if (ambientEnabled) {
                        breathPhase = (breathPhase + dt * 0.14) % 1.0
                        val breathSine = sin(2.0 * PI * breathPhase)
                        val breathLfo = 0.55 + 0.45 * breathSine
                        val swell = if (zenMode) {
                            breathLfo
                        } else if (ambientIntensity >= 0.85) {
                            0.85 + 0.42 * ((ambientIntensity - 0.85) / 0.15)
                        } else {
                            0.65 + 0.20 * ambientIntensity
                        }

                        val shimmerFreq = 261.63 * (1.0 + 0.002 * breathSine)
                        ambientPhase1 = (ambientPhase1 + dt * 130.81) % 1.0
                        ambientPhase2 = (ambientPhase2 + dt * 196.00) % 1.0
                        ambientPhase3 = (ambientPhase3 + dt * shimmerFreq) % 1.0
                        ambientPhase4 = (ambientPhase4 + dt * shimmerFreq * 1.5) % 1.0

                        val white = rng.nextDouble() * 2.0 - 1.0
                        pinkB0 = 0.997 * pinkB0 + white * 0.029
                        pinkB1 = 0.985 * pinkB1 + white * 0.032
                        pinkB2 = 0.950 * pinkB2 + white * 0.048
                        val pinkBreeze = (pinkB0 + pinkB1 + pinkB2) * 0.014 * swell

                        val padBase = (sin(2.0 * PI * ambientPhase1) * 0.45 +
                            sin(2.0 * PI * ambientPhase2) * 0.32) * 0.065 * swell
                        val padL = (padBase + sin(2.0 * PI * ambientPhase3) * 0.028 * swell + pinkBreeze) * ambientVolume
                        val padR = (padBase + sin(2.0 * PI * ambientPhase4) * 0.028 * swell - pinkBreeze * 0.65) * ambientVolume
                        dryL += padL
                        dryR += padR
                        revSendL += padL * 0.35
                        revSendR += padR * 0.35
                    }

                    // 2. Music Sequencer Polyphonic Voices
                    if (activeMusicVoiceCount > 0) {
                        val mVol = musicVolume
                        for (idx in 0 until MAX_MUSIC_POLY) {
                            val mv = musicVoices[idx]
                            if (!mv.active) continue
                            val sample = renderVoiceSample(mv, dt, rng)
                            if (!mv.active) {
                                activeMusicVoiceCount--
                                continue
                            }
                            val gainL = 0.5 * (1.0 - mv.pan) * mVol
                            val gainR = 0.5 * (1.0 + mv.pan) * mVol
                            val sL = sample * gainL
                            val sR = sample * gainR
                            dryL += sL
                            dryR += sR
                            revSendL += sL * mv.reverbSend
                            revSendR += sR * mv.reverbSend
                        }
                    }

                    // 3. Crystal SFX Polyphonic Voices (Stereo panned + Shimmer Reverb send)
                    if (activeVoiceCount > 0) {
                        val sVol = sfxVolume
                        for (idx in 0 until MAX_POLYPHONY) {
                            val v = audioVoices[idx]
                            if (!v.active) continue
                            val sample = renderVoiceSample(v, dt, rng)
                            if (!v.active) {
                                activeVoiceCount--
                                continue
                            }
                            val gainL = 0.5 * (1.0 - v.pan)
                            val gainR = 0.5 * (1.0 + v.pan)
                            val sL = sample * gainL * 1.35 * sVol
                            val sR = sample * gainR * 1.35 * sVol
                            dryL += sL
                            dryR += sR
                            revSendL += sL * v.reverbSend
                            revSendR += sR * v.reverbSend
                        }
                    }

                    // 4. Stereo Ping-Pong Damped Shimmer Delay (Zero heap allocation)
                    val tapL = reverbBufL[reverbIdxL]
                    val tapR = reverbBufR[reverbIdxR]
                    reverbLpL = reverbLpL * 0.65 + tapL * 0.35
                    reverbLpR = reverbLpR * 0.65 + tapR * 0.35
                    reverbBufL[reverbIdxL] = (revSendL + reverbLpR * 0.32).coerceIn(-1.5, 1.5)
                    reverbBufR[reverbIdxR] = (revSendR + reverbLpL * 0.32).coerceIn(-1.5, 1.5)
                    reverbIdxL = (reverbIdxL + 1) % REVERB_LEN_L
                    reverbIdxR = (reverbIdxR + 1) % REVERB_LEN_R

                    val mixL = dryL + tapL * 0.42
                    val mixR = dryR + tapR * 0.42

                    // Smooth menu low-pass ducking sweep + warm analog soft-knee peak limiter (-0.8 dBFS ceiling)
                    val targetMenuBlend = if (menuDucked) 1.0 else 0.0
                    menuLpBlend += (targetMenuBlend - menuLpBlend) * 0.0025
                    val lpFeedback = 0.14 + 0.68 * menuLpBlend
                    val lpDry = 1.0 - lpFeedback
                    warmLpL = warmLpL * lpFeedback + mixL * lpDry
                    warmLpR = warmLpR * lpFeedback + mixR * lpDry
                    val gainScale = duckFactor * (1.0 - 0.18 * menuLpBlend)
                    val inL = warmLpL * gainScale
                    val inR = warmLpR * gainScale
                    val outL = inL / (1.0 + 0.42 * abs(inL))
                    val outR = inR / (1.0 + 0.42 * abs(inR))

                    pcm[i * 2] = (outL.coerceIn(-0.91, 0.91) * 32767.0).toInt().toShort()
                    pcm[i * 2 + 1] = (outR.coerceIn(-0.91, 0.91) * 32767.0).toInt().toShort()
                }

                val written = try {
                    track.write(pcm, 0, pcm.size)
                } catch (_: Exception) {
                    break
                }
                if (written < 0) break
            }
        } catch (_: Throwable) {
            // Never let background audio thread errors terminate the app process
        } finally {
            running = false
            clearVoices()
            synchronized(lifecycleLock) {
                try {
                    audioTrack?.pause()
                } catch (_: Throwable) {}
                try {
                    audioTrack?.flush()
                } catch (_: Throwable) {}
                try {
                    audioTrack?.release()
                } catch (_: Throwable) {}
                if (audioTrack === track) {
                    audioTrack = null
                }
            }
        }
    }

    fun playSound(type: String, cascadeStep: Int, panOverride: Double? = null) {
        if (!sfxEnabled || !running || appPaused || !hasAudioFocus || audioTrack == null) {
            return
        }
        val stereoPan = panOverride?.coerceIn(-0.75, 0.75)
            ?: (((cascadeStep % 5) - 2) * 0.16).coerceIn(-0.45, 0.45)
        var enqueued = true
        when (type) {
            "selectTick" -> {
                enqueueVoice(freq = 1560.0, freqEnd = 1780.0, durationSec = 0.045, gain = 0.14, kind = VoiceKind.LAND_CLINK, pan = stereoPan * 0.5, reverbSend = 0.18)
            }
            "swapWhoosh" -> {
                enqueueVoice(freq = 280.0, freqEnd = 680.0, durationSec = 0.13, gain = 0.18, kind = VoiceKind.WHOOSH, pan = stereoPan * 0.6, reverbSend = 0.22)
            }
            "invalidThud" -> {
                enqueueVoice(freq = 160.0, freqEnd = 86.0, durationSec = 0.14, gain = 0.36, kind = VoiceKind.WOOD_THUD, pan = stereoPan * 0.5, reverbSend = 0.14)
            }
            "matchChime" -> {
                val idx = cascadeStep.coerceIn(0, PENTATONIC_SCALE.size - 1)
                val baseFreq = PENTATONIC_SCALE[idx]
                enqueueVoice(freq = baseFreq, freqEnd = baseFreq * 1.003, durationSec = 0.40, gain = 0.28, kind = VoiceKind.CRYSTAL_CHIME, pan = stereoPan, reverbSend = 0.42)
                enqueueVoice(freq = baseFreq * 1.5, freqEnd = baseFreq * 1.5, durationSec = 0.28, gain = 0.13, kind = VoiceKind.CRYSTAL_CHIME, pan = (-stereoPan * 0.7).coerceIn(-0.7, 0.7), reverbSend = 0.48)
                enqueueVoice(freq = baseFreq * 2.0, freqEnd = baseFreq * 2.0, durationSec = 0.22, gain = if (cascadeStep >= 4) 0.12 else 0.07, kind = VoiceKind.HARP_PLUCK, pan = stereoPan * 0.5, reverbSend = 0.52)
            }
            "landClink" -> {
                enqueueVoice(freq = 1880.0, freqEnd = 1640.0, durationSec = 0.055, gain = 0.10, kind = VoiceKind.LAND_CLINK, pan = stereoPan * 0.7, reverbSend = 0.15)
            }
            "powerBlaster" -> {
                enqueueVoice(freq = 170.0, freqEnd = 40.0, durationSec = 0.42, gain = 0.46, kind = VoiceKind.EXPLOSION, pan = stereoPan * 0.5, reverbSend = 0.32)
                enqueueVoice(freq = 783.99, freqEnd = 1046.50, durationSec = 0.30, gain = 0.20, kind = VoiceKind.CRYSTAL_CHIME, pan = (stereoPan + 0.25).coerceIn(-0.75, 0.75), reverbSend = 0.46)
                enqueueVoice(freq = 1174.66, freqEnd = 1567.98, durationSec = 0.24, gain = 0.14, kind = VoiceKind.CRYSTAL_CHIME, delaySec = 0.05, pan = (stereoPan - 0.25).coerceIn(-0.75, 0.75), reverbSend = 0.46)
            }
            "crossNova", "superNova" -> {
                enqueueVoice(freq = 220.0, freqEnd = 36.0, durationSec = 0.52, gain = 0.50, kind = VoiceKind.EXPLOSION, pan = stereoPan * 0.4, reverbSend = 0.38)
                enqueueVoice(freq = 523.25, freqEnd = 1567.98, durationSec = 0.38, gain = 0.22, kind = VoiceKind.ELECTRIC_ZAP, pan = -0.35, reverbSend = 0.48)
                enqueueVoice(freq = 659.25, freqEnd = 1760.00, durationSec = 0.36, gain = 0.18, kind = VoiceKind.CRYSTAL_CHIME, delaySec = 0.04, pan = 0.35, reverbSend = 0.50)
            }
            "prismaticZap" -> {
                enqueueVoice(freq = 660.0, freqEnd = 1760.0, durationSec = 0.44, gain = 0.30, kind = VoiceKind.ELECTRIC_ZAP, pan = -0.32, reverbSend = 0.48)
                enqueueVoice(freq = 1046.50, freqEnd = 1567.98, durationSec = 0.42, gain = 0.22, kind = VoiceKind.CRYSTAL_CHIME, delaySec = 0.05, pan = 0.32, reverbSend = 0.55)
                enqueueVoice(freq = 1318.51, freqEnd = 2093.00, durationSec = 0.36, gain = 0.16, kind = VoiceKind.HARP_PLUCK, delaySec = 0.11, pan = 0.0, reverbSend = 0.55)
            }
            "stageClear" -> {
                enqueueVoice(freq = 523.25, freqEnd = 523.25, durationSec = 0.34, gain = 0.24, kind = VoiceKind.FANFARE_NOTE, delaySec = 0.00, pan = -0.30, reverbSend = 0.45)
                enqueueVoice(freq = 659.25, freqEnd = 659.25, durationSec = 0.36, gain = 0.24, kind = VoiceKind.FANFARE_NOTE, delaySec = 0.08, pan = 0.30, reverbSend = 0.48)
                enqueueVoice(freq = 783.99, freqEnd = 783.99, durationSec = 0.42, gain = 0.26, kind = VoiceKind.FANFARE_NOTE, delaySec = 0.16, pan = -0.18, reverbSend = 0.50)
                enqueueVoice(freq = 1046.50, freqEnd = 1046.50, durationSec = 0.65, gain = 0.28, kind = VoiceKind.CRYSTAL_CHIME, delaySec = 0.25, pan = 0.18, reverbSend = 0.60)
                enqueueVoice(freq = 1174.66, freqEnd = 1174.66, durationSec = 0.58, gain = 0.16, kind = VoiceKind.HARP_PLUCK, delaySec = 0.28, pan = 0.0, reverbSend = 0.60)
            }
            "iceCrack" -> {
                enqueueVoice(freq = 2500.0, freqEnd = 860.0, durationSec = 0.15, gain = 0.24, kind = VoiceKind.LAND_CLINK, pan = stereoPan, reverbSend = 0.32)
            }
            "digEarth" -> {
                enqueueVoice(freq = 185.0, freqEnd = 82.0, durationSec = 0.14, gain = 0.28, kind = VoiceKind.WOOD_THUD, pan = stereoPan * 0.5, reverbSend = 0.18)
            }
            "chainUnlock" -> {
                enqueueVoice(freq = 1980.0, freqEnd = 1120.0, durationSec = 0.16, gain = 0.26, kind = VoiceKind.HAMMER_BUILD, pan = stereoPan, reverbSend = 0.34)
                enqueueVoice(freq = 1046.50, freqEnd = 1567.98, durationSec = 0.24, gain = 0.16, kind = VoiceKind.CRYSTAL_CHIME, delaySec = 0.04, pan = stereoPan, reverbSend = 0.42)
            }
            "mirrorDeflect" -> {
                enqueueVoice(freq = 1760.0, freqEnd = 2349.32, durationSec = 0.18, gain = 0.20, kind = VoiceKind.CRYSTAL_CHIME, pan = stereoPan, reverbSend = 0.46)
                enqueueVoice(freq = 2637.02, freqEnd = 2093.00, durationSec = 0.22, gain = 0.15, kind = VoiceKind.HARP_PLUCK, delaySec = 0.03, pan = -stereoPan * 0.6, reverbSend = 0.50)
            }
            "magmaHatch" -> {
                enqueueVoice(freq = 150.0, freqEnd = 52.0, durationSec = 0.34, gain = 0.36, kind = VoiceKind.SYNTH_KICK, pan = stereoPan * 0.5, reverbSend = 0.38)
                enqueueVoice(freq = 783.99, freqEnd = 1318.51, durationSec = 0.28, gain = 0.22, kind = VoiceKind.HAMMER_BUILD, delaySec = 0.05, pan = stereoPan, reverbSend = 0.48)
            }
            "diceRattle" -> {
                enqueueVoice(freq = 440.0, freqEnd = 360.0, durationSec = 0.06, gain = 0.22, kind = VoiceKind.DICE_RATTLE, delaySec = 0.00, pan = -0.22, reverbSend = 0.20)
                enqueueVoice(freq = 510.0, freqEnd = 420.0, durationSec = 0.06, gain = 0.20, kind = VoiceKind.DICE_RATTLE, delaySec = 0.07, pan = 0.22, reverbSend = 0.22)
                enqueueVoice(freq = 480.0, freqEnd = 390.0, durationSec = 0.07, gain = 0.24, kind = VoiceKind.DICE_RATTLE, delaySec = 0.15, pan = 0.0, reverbSend = 0.24)
            }
            "pawnHop" -> {
                val idx = cascadeStep.coerceIn(0, PENTATONIC_SCALE.size - 1)
                val f = PENTATONIC_SCALE[idx] * 0.65
                enqueueVoice(freq = f, freqEnd = f * 1.06, durationSec = 0.10, gain = 0.20, kind = VoiceKind.PAWN_HOP, pan = stereoPan * 0.4, reverbSend = 0.28)
            }
            "hammerBuild" -> {
                enqueueVoice(freq = 392.0, freqEnd = 294.0, durationSec = 0.32, gain = 0.34, kind = VoiceKind.HAMMER_BUILD, pan = 0.0, reverbSend = 0.42)
                enqueueVoice(freq = 1046.50, freqEnd = 1567.98, durationSec = 0.35, gain = 0.20, kind = VoiceKind.CRYSTAL_CHIME, delaySec = 0.08, pan = 0.18, reverbSend = 0.50)
            }
            "coinBurst" -> {
                enqueueVoice(freq = 1318.51, freqEnd = 1318.51, durationSec = 0.18, gain = 0.18, kind = VoiceKind.COIN_BURST, delaySec = 0.00, pan = -0.25, reverbSend = 0.35)
                enqueueVoice(freq = 1567.98, freqEnd = 1567.98, durationSec = 0.18, gain = 0.18, kind = VoiceKind.COIN_BURST, delaySec = 0.05, pan = 0.18, reverbSend = 0.35)
                enqueueVoice(freq = 2093.00, freqEnd = 2093.00, durationSec = 0.24, gain = 0.20, kind = VoiceKind.COIN_BURST, delaySec = 0.11, pan = 0.0, reverbSend = 0.42)
            }
            "packTear" -> {
                enqueueVoice(freq = 720.0, freqEnd = 1480.0, durationSec = 0.28, gain = 0.24, kind = VoiceKind.PACK_TEAR, pan = 0.0, reverbSend = 0.36)
                enqueueVoice(freq = 1046.50, freqEnd = 1567.98, durationSec = 0.32, gain = 0.20, kind = VoiceKind.CRYSTAL_CHIME, delaySec = 0.14, pan = 0.0, reverbSend = 0.50)
            }
            "gameOver" -> {
                enqueueVoice(freq = 523.25, freqEnd = 493.88, durationSec = 0.35, gain = 0.24, kind = VoiceKind.FANFARE_NOTE, delaySec = 0.00, pan = -0.22, reverbSend = 0.45)
                enqueueVoice(freq = 392.00, freqEnd = 349.23, durationSec = 0.42, gain = 0.24, kind = VoiceKind.FANFARE_NOTE, delaySec = 0.16, pan = 0.22, reverbSend = 0.50)
                enqueueVoice(freq = 261.63, freqEnd = 261.63, durationSec = 0.65, gain = 0.26, kind = VoiceKind.FM_RHODES, delaySec = 0.34, pan = 0.0, reverbSend = 0.55)
            }
            else -> {
                enqueued = false
            }
        }
        if (enqueued) {
            signalWake()
        }
    }

    fun stop() {
        synchronized(lifecycleLock) {
            stopLocked()
        }
    }

    private fun stopLocked() {
        val threadToJoin = audioThread
        val trackToRelease = audioTrack
        running = false
        audioThread = null
        audioTrack = null

        clearVoices()
        abandonAudioFocus()
        signalWake()
        threadToJoin?.interrupt()

        if (threadToJoin != null) {
            try {
                threadToJoin.join(500)
            } catch (_: InterruptedException) {
                Thread.currentThread().interrupt()
            }
            if (threadToJoin.isAlive && trackToRelease != null) {
                try {
                    trackToRelease.pause()
                    trackToRelease.flush()
                    trackToRelease.stop()
                } catch (_: Exception) {}
                try {
                    threadToJoin.join(500)
                } catch (_: InterruptedException) {
                    Thread.currentThread().interrupt()
                }
            }
        }

        if (trackToRelease != null) {
            try {
                trackToRelease.pause()
                trackToRelease.flush()
                trackToRelease.stop()
            } catch (_: Exception) {}
            if (threadToJoin == null || !threadToJoin.isAlive) {
                try {
                    trackToRelease.release()
                } catch (_: Exception) {}
            }
        }
    }
}
