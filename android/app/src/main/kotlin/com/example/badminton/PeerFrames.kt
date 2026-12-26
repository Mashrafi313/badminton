package com.example.badminton

import java.io.ByteArrayOutputStream
import java.io.DataInputStream
import java.io.IOException
import java.io.InputStream

/**
 * What travels between two phones. A game message is a line of JSON. Anything
 * else is a kind byte, a two byte length and a body. JSON never starts with
 * one of the kind bytes, so the two can share a connection.
 */
object PeerFrames {
    private const val VOICE = 1
    private const val PING = 2
    private const val MAX_LINE = 64 * 1024

    val ping: ByteArray = frame(PING, ByteArray(0))

    fun voice(packet: ByteArray): ByteArray = frame(VOICE, packet)

    private fun frame(kind: Int, body: ByteArray): ByteArray {
        require(body.size <= 0xFFFF)
        return byteArrayOf(kind.toByte(), (body.size shr 8).toByte(), body.size.toByte()) + body
    }

    /** Reads until the other side closes the connection. */
    @Throws(IOException::class)
    fun readAll(
        source: InputStream,
        onMessage: (ByteArray) -> Unit,
        onVoice: (ByteArray) -> Unit,
    ) {
        val input = DataInputStream(source.buffered())
        while (true) {
            when (val first = input.read()) {
                -1 -> return
                VOICE -> onVoice(readBody(input))
                PING -> readBody(input)
                else -> onMessage(readLine(first, input) ?: return)
            }
        }
    }

    private fun readBody(input: DataInputStream): ByteArray =
        ByteArray(input.readUnsignedShort()).also(input::readFully)

    /** Keeps the line break, which Dart uses to find the end. */
    private fun readLine(first: Int, input: InputStream): ByteArray? {
        val line = ByteArrayOutputStream()
        var next = first
        while (true) {
            if (next < 0) return null
            line.write(next)
            if (next == '\n'.code) return line.toByteArray()
            if (line.size() > MAX_LINE) throw IOException("Message is too long")
            next = input.read()
        }
    }
}
