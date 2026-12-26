package com.example.badminton

import java.io.ByteArrayInputStream
import java.net.ServerSocket
import java.net.Socket
import java.util.concurrent.CountDownLatch
import java.util.concurrent.LinkedBlockingQueue
import java.util.concurrent.TimeUnit
import kotlin.math.PI
import kotlin.math.abs
import kotlin.math.sin
import org.junit.Assert.assertArrayEquals
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Test

class VoiceTest {
    private fun tone(frame: Int, loudness: Int) = ShortArray(VoiceCodec.FRAME_SAMPLES) { i ->
        val t = (frame * VoiceCodec.FRAME_SAMPLES + i).toDouble() / VoiceCodec.SAMPLE_RATE
        (sin(2 * PI * 440 * t) * loudness).toInt().toShort()
    }

    @Test
    fun soundSurvivesTheCodec() {
        val encoder = VoiceCodec.Encoder()
        repeat(20) { frame ->
            val original = tone(frame, 8000)
            val decoded = VoiceCodec.decode(encoder.encode(original))!!
            val error = original.indices.sumOf { abs(original[it] - decoded[it]) } / original.size
            // The first frame is spent finding the right volume.
            if (frame > 0) assertTrue("frame $frame is off by $error", error < 400)
        }
    }

    @Test
    fun damagedPacketsAreIgnored() {
        assertNull(VoiceCodec.decode(ByteArray(5)))
        assertNull(VoiceCodec.decode(ByteArray(VoiceCodec.PACKET_BYTES).also { it[2] = 120 }))
        assertNull(VoiceCodec.decode(ByteArray(VoiceCodec.PACKET_BYTES).also { it[2] = -1 }))
    }

    @Test
    fun gateOpensForSpeechAndClosesAfterIt() {
        val gate = VoiceGate()
        assertFalse(gate.isOpen(tone(0, 40), friendIsTalking = false))
        assertTrue(gate.isOpen(tone(1, 4000), friendIsTalking = false))
        val after = (0 until 20).map { gate.isOpen(tone(it, 40), friendIsTalking = false) }
        assertTrue(after.first())
        assertFalse(after.last())
    }

    @Test
    fun gateIgnoresAQuietEchoOfTheFriend() {
        assertTrue(VoiceGate().isOpen(tone(0, 600), friendIsTalking = false))
        assertFalse(VoiceGate().isOpen(tone(0, 600), friendIsTalking = true))
    }

    @Test
    fun voiceAndMessagesShareAConnection() {
        // Holds every byte value, including line breaks and kind bytes.
        val packet = ByteArray(300) { it.toByte() }
        val message = "{\"t\":\"hello\"}\n".toByteArray()
        val stream = PeerFrames.voice(packet) + message + PeerFrames.ping +
            message + PeerFrames.voice(packet)
        val messages = mutableListOf<ByteArray>()
        val voice = mutableListOf<ByteArray>()
        PeerFrames.readAll(ByteArrayInputStream(stream), messages::add, voice::add)
        assertEquals(2, messages.size)
        assertEquals(2, voice.size)
        messages.forEach { assertArrayEquals(message, it) }
        voice.forEach { assertArrayEquals(packet, it) }
    }

    @Test
    fun connectionDeliversThenReportsTheLoss() {
        val server = ServerSocket(0)
        val near = Socket("127.0.0.1", server.localPort)
        val far = server.accept()
        val sender = PeerConnection(near.getInputStream(), near.getOutputStream(), near)
        val receiver = PeerConnection(far.getInputStream(), far.getOutputStream(), far)
        val messages = LinkedBlockingQueue<String>()
        val voice = LinkedBlockingQueue<ByteArray>()
        val lost = CountDownLatch(1)
        receiver.start({ messages.add(String(it)) }, voice::add, lost::countDown)
        sender.start({}, {}, {})
        sender.sendVoice(byteArrayOf(10, 1, 2))
        sender.send("{\"t\":\"bye\"}\n".toByteArray())
        sender.close()
        sender.sendVoice(byteArrayOf(1))
        assertArrayEquals(byteArrayOf(10, 1, 2), voice.poll(5, TimeUnit.SECONDS))
        assertEquals("{\"t\":\"bye\"}\n", messages.poll(5, TimeUnit.SECONDS))
        assertTrue(lost.await(5, TimeUnit.SECONDS))
        receiver.close()
        server.close()
    }
}
