package com.example.badminton

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine

class MainActivity : FlutterActivity() {
    private var links: List<PhoneLink> = emptyList()
    private var updater: AppUpdater? = null
    private var power: PhonePower? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger
        links = listOf(BluetoothMatch(this, messenger), WifiMatch(this, messenger))
        updater = AppUpdater(this, messenger)
        power = PhonePower(this, messenger)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        links.forEach(PhoneLink::dispose)
        links = emptyList()
        updater?.dispose()
        updater = null
        power?.dispose()
        power = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    override fun onStop() {
        links.forEach(PhoneLink::onHidden)
        super.onStop()
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        links.forEach { it.onPermissionResult(requestCode) }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        links.forEach { it.onActivityResult(requestCode, resultCode) }
    }
}
