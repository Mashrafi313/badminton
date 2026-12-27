package com.example.badminton

import android.app.ActivityManager
import android.content.Context
import android.content.pm.PackageManager
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodChannel

/** Tells the game how strong this phone is, so that it can choose a graphics quality. */
class PhonePower(private val context: Context, messenger: BinaryMessenger) {
    private val channel = MethodChannel(messenger, "badminton/phone")

    init {
        channel.setMethodCallHandler { call, result ->
            if (call.method == "power") result.success(read()) else result.notImplemented()
        }
    }

    fun dispose() = channel.setMethodCallHandler(null)

    private fun read(): Map<String, Any> {
        val manager = context.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
        val memory = ActivityManager.MemoryInfo().also(manager::getMemoryInfo)
        return mapOf(
            "memoryMb" to (memory.totalMem / BYTES_PER_MB).toInt(),
            "isLowMemory" to manager.isLowRamDevice,
            "performanceClass" to performanceClass(),
            "vulkanLevel" to vulkanLevel(),
        )
    }

    private fun performanceClass(): Int =
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) Build.VERSION.MEDIA_PERFORMANCE_CLASS else 0

    private fun vulkanLevel(): Int =
        context.packageManager.systemAvailableFeatures
            .firstOrNull { it.name == PackageManager.FEATURE_VULKAN_HARDWARE_LEVEL }
            ?.version ?: 0

    private companion object {
        const val BYTES_PER_MB = 1024L * 1024L
    }
}
