package com.example.badminton

import android.annotation.SuppressLint
import android.media.AudioAttributes
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.AudioTrack
import android.media.MediaRecorder
import android.media.audiofx.AcousticEchoCanceler
import android.media.audiofx.AudioEffect
import android.media.audiofx.NoiseSuppressor
import android.os.SystemClock
import java.util.concurrent.LinkedBlockingQueue
import kotlin.math.max

/** Records this player's voice and plays the friend's. */
class VoiceChat(
    private val send: (ByteArray) -> Unit,
    private val onMicFailed: () -> Unit,
) {
    private var microphone: Microphone? = null
    private var speaker: Speaker? = null
    private var isClosed = false

    @Volatile
    private var friendMuted = false

    @Volatile
    private var lastHeard = 0L

    val isMicOn: Boolean get() = microphone != null

    /** Needs the microphone permission. False when it is not available. */
    @Synchronized
    fun startMic(): Boolean {
        if (isClosed) return false
        if (microphone != null) return true
        val record = openRecorder() ?: return false
        microphone = Microphone(record).also(Thread::start)
        return true
    }

    @Synchronized
    fun stopMic() {
        microphone?.isRunning = false
        microphone = null
    }

    fun muteFriend(muted: Boolean) {
        friendMuted = muted
    }

    @Synchronized
    fun play(packet: ByteArray) {
        if (friendMuted || isClosed) return
        val samples = VoiceCodec.decode(packet) ?: return
        lastHeard = SystemClock.elapsedRealtime()
        val current = speaker ?: openTrack()?.let(::Speaker)?.also(Thread::start) ?: return
        speaker = current
        current.add(samples)
    }

    @Synchronized
    fun close() {
        isClosed = true
        stopMic()
        speaker?.isRunning = false
        speaker = null
    }

    @SuppressLint("MissingPermission") // startMic runs after the permission check.
    private fun openRecorder(): AudioRecord? {
        val smallest = AudioRecord.getMinBufferSize(
            VoiceCodec.SAMPLE_RATE,
            AudioFormat.CHANNEL_IN_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (smallest <= 0) return null
        val record = try {
            AudioRecord(
                MediaRecorder.AudioSource.VOICE_COMMUNICATION,
                VoiceCodec.SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                max(smallest, FRAME_BYTES * 4),
            )
        } catch (_: RuntimeException) {
            return null
        }
        try {
            if (record.state == AudioRecord.STATE_INITIALIZED) {
                record.startRecording()
                if (record.recordingState == AudioRecord.RECORDSTATE_RECORDING) return record
            }
        } catch (_: IllegalStateException) {
            // Another app holds the microphone.
        }
        record.release()
        return null
    }

    /** Plays as game sound, so it follows the speaker, headphones and volume. */
    private fun openTrack(): AudioTrack? {
        val smallest = AudioTrack.getMinBufferSize(
            VoiceCodec.SAMPLE_RATE,
            AudioFormat.CHANNEL_OUT_MONO,
            AudioFormat.ENCODING_PCM_16BIT,
        )
        if (smallest <= 0) return null
        return try {
            AudioTrack.Builder()
                .setAudioAttributes(
                    AudioAttributes.Builder()
                        .setUsage(AudioAttributes.USAGE_GAME)
                        .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                        .build(),
                )
                .setAudioFormat(
                    AudioFormat.Builder()
                        .setSampleRate(VoiceCodec.SAMPLE_RATE)
                        .setChannelMask(AudioFormat.CHANNEL_OUT_MONO)
                        .setEncoding(AudioFormat.ENCODING_PCM_16BIT)
                        .build(),
                )
                .setBufferSizeInBytes(max(smallest, FRAME_BYTES * 2))
                .setTransferMode(AudioTrack.MODE_STREAM)
                .build()
                .apply { play() }
        } catch (_: RuntimeException) {
            null
        }
    }

    private inner class Microphone(private val record: AudioRecord) : Thread("voice-mic") {
        @Volatile
        var isRunning = true

        override fun run() {
            val effects = listOfNotNull(
                attach { AcousticEchoCanceler.create(record.audioSessionId) },
                attach { NoiseSuppressor.create(record.audioSessionId) },
            )
            val encoder = VoiceCodec.Encoder()
            val gate = VoiceGate()
            var samples = ShortArray(VoiceCodec.FRAME_SAMPLES)
            var previous = ShortArray(VoiceCodec.FRAME_SAMPLES)
            var wasOpen = false
            while (isRunning) {
                if (record.read(samples, 0, samples.size) != samples.size) break
                val sinceFriend = SystemClock.elapsedRealtime() - lastHeard
                val isOpen = gate.isOpen(samples, friendIsTalking = sinceFriend < ECHO_MS)
                if (isOpen && isRunning) {
                    // The first sound of a word is often too soft to open the gate.
                    if (!wasOpen) send(encoder.encode(previous))
                    send(encoder.encode(samples))
                }
                wasOpen = isOpen
                samples = previous.also { previous = samples }
            }
            effects.forEach(AudioEffect::release)
            record.release()
            if (isRunning) {
                stopIfCurrent(this)
                onMicFailed()
            }
        }

        /** Some phones list an effect but refuse to create it. */
        private fun attach(create: () -> AudioEffect?): AudioEffect? = try {
            create()?.apply { enabled = true }
        } catch (_: RuntimeException) {
            null
        }
    }

    @Synchronized
    private fun stopIfCurrent(stopped: Microphone) {
        if (microphone === stopped) microphone = null
    }

    /** Fills gaps with silence, and waits briefly so uneven arrival is not heard. */
    private class Speaker(private val track: AudioTrack) : Thread("voice-speaker") {
        @Volatile
        var isRunning = true
        private val waiting = LinkedBlockingQueue<ShortArray>()
        private val silence = ShortArray(VoiceCodec.FRAME_SAMPLES)

        fun add(samples: ShortArray) {
            waiting.add(samples)
            // Skip ahead after a stall instead of staying behind.
            while (waiting.size > MAX_WAITING) waiting.poll()
        }

        override fun run() {
            var isWaiting = true
            while (isRunning) {
                if (isWaiting && waiting.size >= START_WAITING) isWaiting = false
                val next = if (isWaiting) null else waiting.poll()
                if (next == null) isWaiting = true
                val samples = next ?: silence
                if (track.write(samples, 0, samples.size) < 0) break
            }
            track.release()
        }
    }

    private companion object {
        const val FRAME_BYTES = VoiceCodec.FRAME_SAMPLES * 2
        const val ECHO_MS = 300
        const val START_WAITING = 3
        const val MAX_WAITING = 10
    }
}
