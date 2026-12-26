package com.example.badminton

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.Intent
import android.os.Build
import androidx.core.content.FileProvider
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.io.IOException
import java.security.MessageDigest

/** Hands a downloaded update to Android, which asks the player to confirm. */
class AppUpdater(private val activity: Activity, messenger: BinaryMessenger) :
    MethodChannel.MethodCallHandler {
    private val methods = MethodChannel(messenger, "badminton/updates")
    private val folder = File(activity.cacheDir, "updates")

    init {
        methods.setMethodCallHandler(this)
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "installed" -> result.success(installed())
            "install" -> install(
                File(folder, call.argument<String>("file").orEmpty()),
                call.argument<String>("sha256").orEmpty(),
                result,
            )
            else -> result.notImplemented()
        }
    }

    private fun installed(): Map<String, Any?> {
        // Whatever is left here was installed or abandoned.
        folder.deleteRecursively()
        folder.mkdirs()
        val info = activity.packageManager.getPackageInfo(activity.packageName, 0)
        @Suppress("DEPRECATION")
        val build = if (Build.VERSION.SDK_INT >= 28) info.longVersionCode.toInt() else info.versionCode
        return mapOf("build" to build, "version" to info.versionName, "folder" to folder.path)
    }

    private fun install(apk: File, sha256: String, result: MethodChannel.Result) {
        Thread({
            val isComplete = try {
                digest(apk).equals(sha256, ignoreCase = true)
            } catch (_: IOException) {
                false
            }
            activity.runOnUiThread {
                result.success(isComplete && openInstaller(apk))
            }
        }, "update-check").start()
    }

    private fun digest(file: File): String {
        val digest = MessageDigest.getInstance("SHA-256")
        file.inputStream().use { input ->
            val buffer = ByteArray(64 * 1024)
            while (true) {
                val count = input.read(buffer)
                if (count < 0) break
                digest.update(buffer, 0, count)
            }
        }
        return digest.digest().joinToString("") { "%02x".format(it) }
    }

    private fun openInstaller(apk: File): Boolean {
        val uri = FileProvider.getUriForFile(activity, "${activity.packageName}.updates", apk)
        val intent = Intent(Intent.ACTION_VIEW)
            .setDataAndType(uri, "application/vnd.android.package-archive")
            .addFlags(Intent.FLAG_GRANT_READ_URI_PERMISSION)
        return try {
            activity.startActivity(intent)
            true
        } catch (_: ActivityNotFoundException) {
            false
        }
    }

    fun dispose() = methods.setMethodCallHandler(null)
}
