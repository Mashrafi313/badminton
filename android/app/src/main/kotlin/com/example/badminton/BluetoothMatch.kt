package com.example.badminton

import android.Manifest
import android.annotation.SuppressLint
import android.app.Activity
import android.bluetooth.BluetoothAdapter
import android.bluetooth.BluetoothDevice
import android.bluetooth.BluetoothManager
import android.bluetooth.BluetoothServerSocket
import android.bluetooth.BluetoothSocket
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import io.flutter.plugin.common.BinaryMessenger
import java.io.IOException
import java.util.UUID

/** Connects two phones over classic Bluetooth. */
@SuppressLint("MissingPermission") // Every entry point runs behind withPermissions.
class BluetoothMatch(activity: Activity, messenger: BinaryMessenger) :
    PhoneLink(activity, messenger, "bluetooth") {
    private val adapter: BluetoothAdapter? =
        activity.getSystemService(BluetoothManager::class.java)?.adapter

    private var server: BluetoothServerSocket? = null
    private var receiver: BroadcastReceiver? = null

    // Hosting

    override fun host() {
        if (adapter == null) return fail("unsupported")
        val current = session
        withPermissions(REQUIRED) {
            // Also turns Bluetooth on when it is off.
            val intent = Intent(BluetoothAdapter.ACTION_REQUEST_DISCOVERABLE)
                .putExtra(BluetoothAdapter.EXTRA_DISCOVERABLE_DURATION, DISCOVERABLE_SECONDS)
            openScreen(intent) { accepted ->
                if (current != session) return@openScreen
                if (accepted) listen(current) else fail("declined")
            }
        }
    }

    private fun listen(current: Int) {
        val opened = try {
            adapter!!.listenUsingInsecureRfcommWithServiceRecord("Badminton", SERVICE)
        } catch (_: IOException) {
            return fail("failed")
        }
        server = opened
        emit("hosting", "name" to adapter.name)
        Thread {
            try {
                val accepted = opened.accept()
                opened.close()
                main.post { onConnected(connectionOver(accepted), current) }
            } catch (_: IOException) {
                main.post { if (current == session) fail("failed") }
            }
        }.start()
    }

    // Joining

    override fun scan() {
        if (adapter == null) return fail("unsupported")
        val current = session
        withPermissions(REQUIRED) {
            if (adapter.isEnabled) {
                discover()
            } else {
                openScreen(Intent(BluetoothAdapter.ACTION_REQUEST_ENABLE)) { accepted ->
                    if (current != session) return@openScreen
                    if (accepted) discover() else fail("declined")
                }
            }
        }
    }

    private fun discover() {
        stopDiscovery()
        val found = object : BroadcastReceiver() {
            override fun onReceive(context: Context, intent: Intent) {
                if (intent.action == BluetoothAdapter.ACTION_DISCOVERY_FINISHED) {
                    emit("scanDone")
                    return
                }
                @Suppress("DEPRECATION")
                intent.getParcelableExtra<BluetoothDevice>(BluetoothDevice.EXTRA_DEVICE)
                    ?.let { report(it, paired = false) }
            }
        }
        val filter = IntentFilter().apply {
            addAction(BluetoothDevice.ACTION_FOUND)
            addAction(BluetoothDevice.ACTION_NAME_CHANGED)
            addAction(BluetoothAdapter.ACTION_DISCOVERY_FINISHED)
        }
        if (Build.VERSION.SDK_INT >= 33) {
            activity.registerReceiver(found, filter, Context.RECEIVER_EXPORTED)
        } else {
            activity.registerReceiver(found, filter)
        }
        receiver = found
        emit("scanning")
        adapter!!.bondedDevices.forEach { report(it, paired = true) }
        if (!adapter.startDiscovery()) emit("scanDone")
    }

    /** Skips headphones, watches and other things that can't run the game. */
    private fun report(device: BluetoothDevice, paired: Boolean) {
        val name = device.name ?: return
        val kind = device.bluetoothClass?.majorDeviceClass
        if (kind != null && kind !in PLAYABLE) return
        emit("found", "name" to name, "address" to device.address, "paired" to paired)
    }

    override fun connect(address: String) {
        stopDiscovery()
        val current = session
        val device = try {
            adapter!!.getRemoteDevice(address)
        } catch (_: IllegalArgumentException) {
            return fail("failed")
        }
        Thread {
            var pending: BluetoothSocket? = null
            try {
                pending = device.createInsecureRfcommSocketToServiceRecord(SERVICE)
                pending.connect()
                val connected = pending
                main.post { onConnected(connectionOver(connected), current) }
            } catch (_: IOException) {
                closeQuietly(pending)
                main.post { if (current == session) fail("unreachable") }
            } catch (_: SecurityException) {
                closeQuietly(pending)
                main.post { if (current == session) fail("permission") }
            }
        }.start()
    }

    private fun connectionOver(socket: BluetoothSocket) =
        PeerConnection(socket.inputStream, socket.outputStream, socket)

    // Ending

    override fun stopSearching() {
        stopDiscovery()
        closeQuietly(server)
        server = null
    }

    private fun stopDiscovery() {
        receiver?.let(activity::unregisterReceiver)
        receiver = null
        try {
            adapter?.cancelDiscovery()
        } catch (_: SecurityException) {
            // Nothing was running if the permission was never granted.
        }
    }

    private companion object {
        val SERVICE: UUID = UUID.fromString("6f1d3c52-8a0b-4a57-9a35-2f4be0c7ba11")
        const val DISCOVERABLE_SECONDS = 180

        val PLAYABLE = setOf(
            android.bluetooth.BluetoothClass.Device.Major.PHONE,
            android.bluetooth.BluetoothClass.Device.Major.COMPUTER,
            android.bluetooth.BluetoothClass.Device.Major.UNCATEGORIZED,
        )

        /** Before Android 12 the system only finds devices with location. */
        val REQUIRED = if (Build.VERSION.SDK_INT >= 31) {
            listOf(
                Manifest.permission.BLUETOOTH_CONNECT,
                Manifest.permission.BLUETOOTH_SCAN,
                Manifest.permission.BLUETOOTH_ADVERTISE,
            )
        } else {
            listOf(Manifest.permission.ACCESS_FINE_LOCATION)
        }
    }
}
