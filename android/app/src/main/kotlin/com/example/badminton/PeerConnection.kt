package com.example.badminton

import java.io.Closeable
import java.io.IOException
import java.io.InputStream
import java.io.OutputStream
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException
import java.util.concurrent.TimeUnit
import java.util.concurrent.atomic.AtomicInteger

/** An open connection to the other phone, over any kind of socket. */
class PeerConnection(
    private val input: InputStream,
    private val output: OutputStream,
    private val socket: Closeable,
) {
    private val writer = Executors.newSingleThreadScheduledExecutor()
    private val waitingVoice = AtomicInteger()

    /** Every callback runs on a background thread. */
    fun start(
        onMessage: (ByteArray) -> Unit,
        onVoice: (ByteArray) -> Unit,
        onLost: () -> Unit,
    ) {
        Thread({
            try {
                PeerFrames.readAll(input, onMessage, onVoice)
            } catch (_: IOException) {
                // The other phone left or went out of range.
            }
            closeQuietly(socket)
            onLost()
        }, "peer-reader").start()
    }

    /** Lets both phones notice when a quiet connection has died. */
    fun keepAlive(everySeconds: Long) {
        writer.scheduleWithFixedDelay(
            { write(PeerFrames.ping) },
            everySeconds,
            everySeconds,
            TimeUnit.SECONDS,
        )
    }

    fun send(message: ByteArray) = enqueue { write(message) }

    /** Drops voice on a slow connection, so it never holds up the game. */
    fun sendVoice(packet: ByteArray) {
        if (waitingVoice.get() >= MAX_WAITING_VOICE) return
        waitingVoice.incrementAndGet()
        enqueue {
            waitingVoice.decrementAndGet()
            write(PeerFrames.voice(packet))
        }
    }

    /** Sends what is already waiting, such as a goodbye, before closing. */
    fun close() {
        enqueue { closeQuietly(socket) }
        writer.shutdown()
    }

    private fun enqueue(task: () -> Unit) {
        try {
            writer.execute(task)
        } catch (_: RejectedExecutionException) {
            // Closed in the meantime.
        }
    }

    private fun write(bytes: ByteArray) {
        try {
            output.write(bytes)
        } catch (_: IOException) {
            // Closing also ends the reader, which reports the loss.
            closeQuietly(socket)
        }
    }

    private companion object {
        const val MAX_WAITING_VOICE = 4
    }
}

fun closeQuietly(target: Closeable?) {
    try {
        target?.close()
    } catch (_: IOException) {
        // Already closed.
    }
}
