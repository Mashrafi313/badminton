package com.example.badminton

import kotlin.math.max
import kotlin.math.min
import kotlin.math.sqrt

/** Opens only while someone talks, so background noise is not sent. */
class VoiceGate {
    private var noise = MIN_NOISE
    private var openFrames = 0

    /**
     * While the friend's voice is playing it takes a louder sound to open the
     * gate, because the microphone may be hearing this phone's own speaker.
     */
    fun isOpen(samples: ShortArray, friendIsTalking: Boolean): Boolean {
        val level = sqrt(samples.sumOf { it.toDouble() * it } / samples.size)
        noise = if (level < noise) max(level, MIN_NOISE) else min(noise * NOISE_RISE, MAX_NOISE)
        val needed = noise * 3 * if (friendIsTalking) 3 else 1
        if (level > needed) openFrames = HOLD_FRAMES else if (openFrames > 0) openFrames--
        return openFrames > 0
    }

    private companion object {
        const val MIN_NOISE = 60.0
        const val MAX_NOISE = 900.0
        const val NOISE_RISE = 1.002

        /** 300 ms, which covers the gaps between words. */
        const val HOLD_FRAMES = 15
    }
}
