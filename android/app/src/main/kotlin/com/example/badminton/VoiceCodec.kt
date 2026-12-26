package com.example.badminton

/**
 * IMA ADPCM: a quarter of the size of plain sound, and quick on any phone.
 * Each packet stands alone, so a dropped one does not spoil the next.
 */
object VoiceCodec {
    const val SAMPLE_RATE = 16_000

    /** 20 ms of sound. */
    const val FRAME_SAMPLES = 320

    private const val HEADER_BYTES = 3
    const val PACKET_BYTES = HEADER_BYTES + FRAME_SAMPLES / 2

    private val INDEX_CHANGES = intArrayOf(-1, -1, -1, -1, 2, 4, 6, 8)
    private val STEPS = intArrayOf(
        7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60,
        66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371,
        408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878,
        2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845,
        8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086,
        29794, 32767,
    )

    private class State(var value: Int, var index: Int) {
        fun apply(code: Int): Int {
            val step = STEPS[index]
            var change = step shr 3
            if (code and 4 != 0) change += step
            if (code and 2 != 0) change += step shr 1
            if (code and 1 != 0) change += step shr 2
            if (code and 8 != 0) change = -change
            value = (value + change).coerceIn(-32768, 32767)
            index = (index + INDEX_CHANGES[code and 7]).coerceIn(0, STEPS.lastIndex)
            return value
        }

        fun codeFor(sample: Int): Int {
            var gap = sample - value
            var code = 0
            if (gap < 0) {
                code = 8
                gap = -gap
            }
            var step = STEPS[index]
            for (bit in intArrayOf(4, 2, 1)) {
                if (gap >= step) {
                    code = code or bit
                    gap -= step
                }
                step = step shr 1
            }
            return code
        }
    }

    class Encoder {
        private val state = State(0, 0)

        fun encode(samples: ShortArray): ByteArray {
            require(samples.size == FRAME_SAMPLES)
            val packet = ByteArray(PACKET_BYTES)
            packet[0] = (state.value shr 8).toByte()
            packet[1] = state.value.toByte()
            packet[2] = state.index.toByte()
            for (i in samples.indices) {
                val code = state.codeFor(samples[i].toInt())
                state.apply(code)
                val at = HEADER_BYTES + i / 2
                packet[at] = (packet[at].toInt() or (code shl (i % 2 * 4))).toByte()
            }
            return packet
        }
    }

    /** Null when the packet is damaged. */
    fun decode(packet: ByteArray): ShortArray? {
        if (packet.size != PACKET_BYTES || packet[2] !in 0..STEPS.lastIndex) return null
        val start = (packet[0].toInt() shl 8) or (packet[1].toInt() and 0xFF)
        val state = State(start, packet[2].toInt())
        return ShortArray(FRAME_SAMPLES) { i ->
            val pair = packet[HEADER_BYTES + i / 2].toInt()
            state.apply((pair shr (i % 2 * 4)) and 0xF).toShort()
        }
    }
}
