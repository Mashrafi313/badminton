package com.example.badminton

import android.app.Activity
import android.net.ConnectivityManager
import android.net.LinkProperties
import android.net.Network
import android.net.wifi.WifiManager
import android.os.Build
import android.provider.Settings
import io.flutter.plugin.common.BinaryMessenger
import java.io.Closeable
import java.io.IOException
import java.net.DatagramPacket
import java.net.DatagramSocket
import java.net.InetAddress
import java.net.InetSocketAddress
import java.net.InterfaceAddress
import java.net.NetworkInterface
import java.net.ServerSocket
import java.net.Socket
import java.net.SocketException
import java.net.SocketTimeoutException

/**
 * Connects two phones on the same Wi-Fi, or with one on the other's hotspot.
 * The host announces itself every second and the other phone listens for it.
 */
class WifiMatch(activity: Activity, messenger: BinaryMessenger) :
    PhoneLink(activity, messenger, "wifi") {
    private val connectivity = activity.getSystemService(ConnectivityManager::class.java)
    private val wifi = activity.applicationContext.getSystemService(WifiManager::class.java)

    /** The open server or listener. Closing it ends the thread that uses it. */
    private var searching: Closeable? = null
    private var multicast: WifiManager.MulticastLock? = null

    private class Route(val address: InterfaceAddress, val network: Network?)

    override fun host() {
        if (localRoutes().isEmpty()) return fail("noNetwork")
        val current = session
        val server = try {
            ServerSocket().apply {
                reuseAddress = true
                bind(InetSocketAddress(PORT))
            }
        } catch (_: IOException) {
            return fail("failed")
        }
        searching = server
        val name = phoneName()
        emit("hosting", "name" to name)
        Thread({ announce(server, name) }, "wifi-announce").start()
        Thread({
            try {
                val accepted = server.accept()
                server.close()
                connected(accepted, current)
            } catch (_: IOException) {
                main.post { if (current == session) fail("failed") }
            }
        }, "wifi-host").start()
    }

    private fun announce(server: ServerSocket, name: String) {
        val message = (GREETING + name).toByteArray()
        while (!server.isClosed) {
            for (route in localRoutes()) {
                try {
                    DatagramSocket().use { socket ->
                        route.network?.bindSocket(socket)
                        socket.broadcast = true
                        val target = InetSocketAddress(route.address.broadcast, PORT)
                        socket.send(DatagramPacket(message, message.size, target))
                    }
                } catch (_: IOException) {
                    // This network just went away. The next round tries again.
                }
            }
            Thread.sleep(ANNOUNCE_MS)
        }
    }

    override fun scan() {
        if (localRoutes().isEmpty()) return fail("noNetwork")
        val current = session
        val listener = try {
            DatagramSocket(null).apply {
                reuseAddress = true
                bind(InetSocketAddress(PORT))
                soTimeout = 500
            }
        } catch (_: SocketException) {
            return fail("failed")
        }
        searching = listener
        // Many phones ignore announcements without this.
        multicast = wifi?.createMulticastLock("badminton")?.apply {
            setReferenceCounted(false)
            acquire()
        }
        emit("scanning")
        Thread({
            listen(listener, current)
            listener.close()
            main.post {
                if (current != session || searching !== listener) return@post
                stopSearching()
                emit("scanDone")
            }
        }, "wifi-scan").start()
    }

    private fun listen(listener: DatagramSocket, current: Int) {
        val end = System.nanoTime() + SCAN_SECONDS * 1_000_000_000L
        val packet = DatagramPacket(ByteArray(512), 512)
        while (System.nanoTime() < end) {
            try {
                packet.length = packet.data.size
                listener.receive(packet)
            } catch (_: SocketTimeoutException) {
                continue
            } catch (_: IOException) {
                return
            }
            val text = String(packet.data, 0, packet.length)
            if (!text.startsWith(GREETING)) continue
            val address = packet.address.hostAddress ?: continue
            main.post {
                if (current != session) return@post
                emit(
                    "found",
                    "name" to text.removePrefix(GREETING),
                    "address" to address,
                    "paired" to false,
                )
            }
        }
    }

    override fun connect(address: String) {
        stopSearching()
        val current = session
        Thread({
            val socket = Socket()
            try {
                val target = InetAddress.getByName(address)
                networkFor(target)?.bindSocket(socket)
                socket.connect(InetSocketAddress(target, PORT), CONNECT_MS)
                connected(socket, current)
            } catch (_: IOException) {
                closeQuietly(socket)
                main.post { if (current == session) fail("unreachable") }
            }
        }, "wifi-join").start()
    }

    @Throws(IOException::class)
    private fun connected(socket: Socket, current: Int) {
        socket.tcpNoDelay = true
        // Longer than several missed pings means the other phone is gone.
        socket.soTimeout = SILENCE_MS
        val opened = PeerConnection(socket.getInputStream(), socket.getOutputStream(), socket)
        opened.keepAlive(PING_SECONDS)
        main.post { onConnected(opened, current) }
    }

    override fun stopSearching() {
        closeQuietly(searching)
        searching = null
        multicast?.release()
        multicast = null
    }

    // Networks

    /** Includes this phone's own hotspot, which Android does not list as a network. */
    private fun localRoutes(): List<Route> = try {
        val networks = networks()
        NetworkInterface.getNetworkInterfaces().toList()
            .filter { it.isUp && !it.isLoopback && !it.isPointToPoint }
            .flatMap { card ->
                val network = networks.firstOrNull { it.second.interfaceName == card.name }?.first
                card.interfaceAddresses
                    .filter { it.broadcast != null }
                    .map { Route(it, network) }
            }
    } catch (_: SocketException) {
        emptyList()
    }

    /**
     * A Wi-Fi without internet is not the one Android uses by default, so the
     * connection has to name it.
     */
    private fun networkFor(target: InetAddress): Network? = networks().firstOrNull { (_, link) ->
        link.routes.any { !it.isDefaultRoute && it.matches(target) }
    }?.first

    @Suppress("DEPRECATION")
    private fun networks(): List<Pair<Network, LinkProperties>> =
        connectivity.allNetworks.mapNotNull { network ->
            connectivity.getLinkProperties(network)?.let { network to it }
        }

    private fun phoneName(): String {
        val chosen = if (Build.VERSION.SDK_INT >= 25) {
            Settings.Global.getString(activity.contentResolver, Settings.Global.DEVICE_NAME)
        } else {
            null
        }
        return (chosen?.takeIf(String::isNotBlank) ?: Build.MODEL).take(40)
    }

    private companion object {
        const val PORT = 47615
        const val GREETING = "BADMINTON1|"
        const val ANNOUNCE_MS = 1000L
        const val SCAN_SECONDS = 15
        const val CONNECT_MS = 5000
        const val PING_SECONDS = 3L
        const val SILENCE_MS = 20_000
    }
}
