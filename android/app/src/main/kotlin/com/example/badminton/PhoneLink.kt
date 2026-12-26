package com.example.badminton

import android.Manifest
import android.app.Activity
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

/**
 * One way of reaching another phone. Subclasses find it and open a connection;
 * the game messages and voice that follow are the same for all of them.
 */
abstract class PhoneLink(
    protected val activity: Activity,
    messenger: BinaryMessenger,
    name: String,
) : MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private val methods = MethodChannel(messenger, "badminton/$name")
    private val events = EventChannel(messenger, "badminton/$name/events")
    protected val main = Handler(Looper.getMainLooper())

    private var sink: EventChannel.EventSink? = null
    private var connection: PeerConnection? = null
    private var voice: VoiceChat? = null
    private var afterPermission: (() -> Unit)? = null
    private var afterScreen: ((Boolean) -> Unit)? = null

    /** Changes on every close, so results from an old attempt are dropped. */
    @Volatile
    protected var session = 0
        private set

    init {
        methods.setMethodCallHandler(this)
        events.setStreamHandler(this)
    }

    protected abstract fun host()

    protected abstract fun scan()

    protected abstract fun connect(address: String)

    /** Ends hosting and scanning. */
    protected abstract fun stopSearching()

    override fun onListen(arguments: Any?, sink: EventChannel.EventSink?) {
        this.sink = sink
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "host" -> {
                result.success(null)
                close()
                host()
            }
            "scan" -> {
                result.success(null)
                close()
                scan()
            }
            "connect" -> {
                result.success(null)
                connect(call.argument<String>("address").orEmpty())
            }
            "send" -> {
                result.success(null)
                call.arguments<ByteArray>()?.let { connection?.send(it) }
            }
            "startMic" -> startMic(result)
            "stopMic" -> {
                voice?.stopMic()
                result.success(null)
            }
            "muteFriend" -> {
                voice?.muteFriend(call.arguments<Boolean>() ?: false)
                result.success(null)
            }
            "close" -> {
                close()
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    // Playing

    protected fun onConnected(opened: PeerConnection, current: Int) {
        if (current != session) return opened.close()
        stopSearching()
        val chat = VoiceChat(
            send = opened::sendVoice,
            onMicFailed = { main.post { if (current == session) emit("micStopped") } },
        )
        connection = opened
        voice = chat
        emit("connected")
        opened.start(
            onMessage = { bytes ->
                main.post { if (current == session) emit("data", "bytes" to bytes) }
            },
            onVoice = chat::play,
            onLost = { main.post { onLost(current) } },
        )
    }

    private fun onLost(current: Int) {
        if (current != session) return
        close()
        emit("disconnected")
    }

    // Voice

    private fun startMic(result: MethodChannel.Result) {
        val current = session
        askFor(listOf(Manifest.permission.RECORD_AUDIO)) { granted ->
            val chat = voice
            result.success(
                when {
                    !granted -> "permission"
                    current != session || chat == null -> "disconnected"
                    chat.startMic() -> "on"
                    else -> "failed"
                },
            )
        }
    }

    /** Nobody should be heard while the game is out of sight. */
    fun onHidden() {
        val chat = voice ?: return
        if (!chat.isMicOn) return
        chat.stopMic()
        emit("micStopped")
    }

    // Permissions and system screens

    protected fun withPermissions(needed: List<String>, action: () -> Unit) {
        val current = session
        askFor(needed) { granted ->
            if (current == session) if (granted) action() else fail("permission")
        }
    }

    private fun askFor(needed: List<String>, callback: (Boolean) -> Unit) {
        fun isGranted() = needed.all {
            activity.checkSelfPermission(it) == PackageManager.PERMISSION_GRANTED
        }
        if (isGranted()) return callback(true)
        // A question that was still open gets its answer from what is granted.
        afterPermission?.invoke()
        afterPermission = { callback(isGranted()) }
        activity.requestPermissions(needed.toTypedArray(), PERMISSION_REQUEST)
    }

    fun onPermissionResult(requestCode: Int) {
        if (requestCode != PERMISSION_REQUEST) return
        val callback = afterPermission ?: return
        afterPermission = null
        callback()
    }

    protected fun openScreen(intent: Intent, callback: (Boolean) -> Unit) {
        afterScreen = callback
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, SCREEN_REQUEST)
    }

    fun onActivityResult(requestCode: Int, resultCode: Int) {
        if (requestCode != SCREEN_REQUEST) return
        val callback = afterScreen ?: return
        afterScreen = null
        callback(resultCode != Activity.RESULT_CANCELED)
    }

    // Ending

    private fun close() {
        session++
        stopSearching()
        voice?.close()
        voice = null
        connection?.close()
        connection = null
    }

    fun dispose() {
        close()
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
        sink = null
    }

    protected fun fail(reason: String) = emit("error", "reason" to reason)

    protected fun emit(type: String, vararg values: Pair<String, Any?>) {
        sink?.success(mapOf("type" to type, *values))
    }

    private companion object {
        const val PERMISSION_REQUEST = 7101
        const val SCREEN_REQUEST = 7102
    }
}
