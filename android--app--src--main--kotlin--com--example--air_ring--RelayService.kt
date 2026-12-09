package com.example.air_ring

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.Service
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.content.pm.ServiceInfo
import android.os.Build
import android.os.Handler
import android.os.IBinder
import android.os.Looper
import android.os.PowerManager
import android.service.notification.StatusBarNotification
import android.telephony.PhoneStateListener
import android.telephony.TelephonyCallback
import android.telephony.TelephonyManager
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/**
 * Foreground service that owns a headless Flutter engine. The engine runs
 * `airRingRelay` (lib/main.dart), which talks to the Fitbit Air. Notifications
 * arrive from [RelayListener]; ringing phone calls from the phone state.
 */
class RelayService : Service() {

    private val handler = Handler(Looper.getMainLooper())
    private var engine: FlutterEngine? = null
    private var worker: MethodChannel? = null
    private var ready = false
    private var ringing = false
    private var wakeLock: PowerManager.WakeLock? = null
    private var telephonyCallback: Any? = null
    private var phoneListener: Any? = null
    private val seen = LinkedHashMap<String, Long>()
    private var ringKey: String? = null
    private var lowAlerted = 0
    private var misses = 0
    private var offlineAlerted = false
    private val checkTask = object : Runnable {
        override fun run() {
            checkAir()
            handler.postDelayed(this, CHECK_MS)
        }
    }

    override fun onBind(intent: Intent?): IBinder? = null

    override fun onStartCommand(intent: Intent?, flags: Int, startId: Int): Int {
        if (engine != null) return START_STICKY
        try {
            startInForeground()
        } catch (e: Exception) {
            stopSelf()
            return START_NOT_STICKY
        }
        active = this
        startWorker()
        return START_STICKY
    }

    private fun startInForeground() {
        val manager = getSystemService(NotificationManager::class.java)
        manager.createNotificationChannel(
            NotificationChannel(CHANNEL, "Air Ring is on", NotificationManager.IMPORTANCE_LOW)
        )
        val open = PendingIntent.getActivity(
            this, 0, Intent(this, MainActivity::class.java),
            PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
        )
        val notification = Notification.Builder(this, CHANNEL)
            .setSmallIcon(applicationInfo.icon)
            .setContentTitle("Air Ring is on")
            .setContentText("Buzzing your Fitbit Air for the apps you chose")
            .setContentIntent(open)
            .setOngoing(true)
            .build()
        if (Build.VERSION.SDK_INT >= 29) {
            startForeground(NOTIFICATION_ID, notification, ServiceInfo.FOREGROUND_SERVICE_TYPE_CONNECTED_DEVICE)
        } else {
            startForeground(NOTIFICATION_ID, notification)
        }
    }

    private fun startWorker() {
        try {
            val loader = FlutterInjector.instance().flutterLoader()
            loader.startInitialization(applicationContext)
            loader.ensureInitializationComplete(applicationContext, null)
            val relayEngine = FlutterEngine(applicationContext)
            engine = relayEngine
            val channel = MethodChannel(relayEngine.dartExecutor.binaryMessenger, WORKER_CHANNEL)
            worker = channel
            channel.setMethodCallHandler { call, result ->
                if (call.method == "ready") {
                    ready = true
                    listenForCalls()
                    handler.removeCallbacks(checkTask)
                    handler.postDelayed(checkTask, FIRST_CHECK_MS)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
            relayEngine.dartExecutor.executeDartEntrypoint(
                DartExecutor.DartEntrypoint(loader.findAppBundlePath(), "airRingRelay")
            )
        } catch (e: Exception) {
            stopSelf()
        }
    }

    // ---------------------------------------------------------------- notifications

    fun onNotification(sbn: StatusBarNotification) {
        if (!ready) return
        val rules = RelayRules.read(this)
        // WhatsApp: calls only. Its chat messages never buzz the Air.
        if (sbn.packageName in WHATSAPP) {
            whatsappCall(sbn, rules)
            return
        }
        val pulses = rules.pulsesFor(sbn.packageName)
        if (pulses <= 0) return
        val n = sbn.notification
        if (n.flags and Notification.FLAG_GROUP_SUMMARY != 0) return
        if (n.flags and Notification.FLAG_ONGOING_EVENT != 0) return
        if (n.category == Notification.CATEGORY_CALL) return
        val age = System.currentTimeMillis() - sbn.postTime
        if (age > STALE_MS) return
        // The same notification updated with nothing new (progress, read receipts).
        val had = seen.containsKey(sbn.key)
        if (seen[sbn.key] == sbn.postTime) return
        seen[sbn.key] = sbn.postTime
        while (seen.size > 200) {
            val first = seen.keys.iterator().next()
            seen.remove(first)
        }
        if (had && n.flags and Notification.FLAG_ONLY_ALERT_ONCE != 0) return
        if (rules.inQuiet()) return
        val label = rules.labels[sbn.packageName] ?: sbn.packageName
        awake(60_000)
        worker?.invokeMethod(
            "buzz",
            mapOf("pulses" to pulses, "expiresAt" to System.currentTimeMillis() + EXPIRY_MS),
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    val status = (result as? Map<*, *>)?.get("status")
                    if (status != "expired") {
                        RelayHistory.add(applicationContext, sbn.packageName, label, pulses, status == "completed", false)
                    }
                }

                override fun error(code: String, message: String?, details: Any?) {
                    RelayHistory.add(applicationContext, sbn.packageName, label, pulses, false, false)
                }

                override fun notImplemented() {}
            }
        )
    }

    /** An incoming WhatsApp call: ring like a phone call. Anything else from WhatsApp is ignored. */
    private fun whatsappCall(sbn: StatusBarNotification, rules: RelayRules) {
        val n = sbn.notification
        val isCall = n.category == Notification.CATEGORY_CALL
        // Incoming = a full-screen call screen, or Answer and Decline buttons. An ongoing call has one (Hang up).
        val incoming = isCall && (n.fullScreenIntent != null || (n.actions?.size ?: 0) >= 2)
        if (incoming) {
            if (!rules.callsOn || ringing) return
            if (System.currentTimeMillis() - sbn.postTime > STALE_MS) return
            ringKey = sbn.key
            startCallRing("WhatsApp call")
        } else if (sbn.key == ringKey) {
            // The same call notification changed into an ongoing call: it was answered.
            stopCallRing()
        }
    }

    fun onNotificationGone(sbn: StatusBarNotification) {
        if (sbn.key == ringKey) stopCallRing()
    }

    // ---------------------------------------------------------------- phone calls

    private fun listenForCalls() {
        if (checkSelfPermission(android.Manifest.permission.READ_PHONE_STATE) != PackageManager.PERMISSION_GRANTED) return
        if (telephonyCallback != null || phoneListener != null) return
        val tm = getSystemService(TelephonyManager::class.java) ?: return
        try {
            if (Build.VERSION.SDK_INT >= 31) {
                val cb = object : TelephonyCallback(), TelephonyCallback.CallStateListener {
                    override fun onCallStateChanged(state: Int) {
                        onCallState(state)
                    }
                }
                telephonyCallback = cb
                tm.registerTelephonyCallback(mainExecutor, cb)
            } else {
                @Suppress("DEPRECATION")
                val l = object : PhoneStateListener() {
                    @Deprecated("Deprecated in Java")
                    override fun onCallStateChanged(state: Int, phoneNumber: String?) {
                        onCallState(state)
                    }
                }
                phoneListener = l
                @Suppress("DEPRECATION")
                tm.listen(l, PhoneStateListener.LISTEN_CALL_STATE)
            }
        } catch (e: Exception) {
            // Without the phone state permission, calls simply are not relayed.
        }
    }

    private fun stopListeningForCalls() {
        val tm = getSystemService(TelephonyManager::class.java) ?: return
        try {
            val cb = telephonyCallback
            if (Build.VERSION.SDK_INT >= 31 && cb is TelephonyCallback) {
                tm.unregisterTelephonyCallback(cb)
            }
            val l = phoneListener
            if (l is PhoneStateListener) {
                @Suppress("DEPRECATION")
                tm.listen(l, PhoneStateListener.LISTEN_NONE)
            }
        } catch (e: Exception) {
        }
        telephonyCallback = null
        phoneListener = null
    }

    private fun onCallState(state: Int) {
        if (state == TelephonyManager.CALL_STATE_RINGING) startCallRing() else stopCallRing()
    }

    private fun startCallRing(label: String = "Phone call") {
        if (!ready || ringing) return
        val rules = RelayRules.read(this)
        if (!rules.callsOn) return
        ringing = true
        awake(75_000)
        worker?.invokeMethod(
            "callRing",
            mapOf("style" to rules.callStyle),
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    val status = (result as? Map<*, *>)?.get("status")
                    RelayHistory.add(applicationContext, "call", label, 0, status == "completed", true)
                }

                override fun error(code: String, message: String?, details: Any?) {
                    RelayHistory.add(applicationContext, "call", label, 0, false, true)
                }

                override fun notImplemented() {}
            }
        )
    }

    private fun stopCallRing() {
        if (!ringing) return
        ringing = false
        ringKey = null
        worker?.invokeMethod("stopRing", null)
    }

    // ---------------------------------------------------------------- Air alerts

    /** Every few minutes: read the battery. Low battery, or no answer twice in a row, shows a phone notification. */
    private fun checkAir() {
        val w = worker
        if (!ready || w == null || ringing) return
        val rules = RelayRules.read(this)
        if (!rules.alertsOn) return
        awake(45_000)
        w.invokeMethod("readBattery", null, object : MethodChannel.Result {
            override fun success(result: Any?) {
                val m = result as? Map<*, *>
                val percent = (m?.get("percent") as? Number)?.toInt()
                val charging = m?.get("onCharger") == true
                misses = 0
                offlineAlerted = false
                batteryLevel(percent, charging)
            }

            override fun error(code: String, message: String?, details: Any?) {
                misses++
                if (misses >= 2 && !offlineAlerted) {
                    offlineAlerted = true
                    alert(ID_OFFLINE, "Can't reach your Air",
                        "It may be out of range, switched off or busy syncing. Open Air Ring if this keeps happening.")
                }
            }

            override fun notImplemented() {}
        })
    }

    private fun batteryLevel(percent: Int?, charging: Boolean) {
        if (percent == null) return
        if (charging || percent >= 30) {
            lowAlerted = 0
            return
        }
        val rules = RelayRules.read(this)
        if (rules.inQuiet()) return
        if (percent <= 10 && lowAlerted < 2) {
            lowAlerted = 2
            alert(ID_BATTERY, "Air battery very low", "$percent% left. Charge your Air soon.")
        } else if (percent <= 20 && lowAlerted < 1) {
            lowAlerted = 1
            alert(ID_BATTERY, "Air battery low", "$percent% left.")
        }
    }

    private fun alert(id: Int, title: String, text: String) {
        try {
            if (checkSelfPermission(android.Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED) return
            if (RelayRules.read(this).inQuiet()) return
            val manager = getSystemService(NotificationManager::class.java)
            manager.createNotificationChannel(
                NotificationChannel(ALERT_CHANNEL, "Air alerts", NotificationManager.IMPORTANCE_DEFAULT)
            )
            val open = PendingIntent.getActivity(
                this, 1, Intent(this, MainActivity::class.java),
                PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT
            )
            manager.notify(
                id,
                Notification.Builder(this, ALERT_CHANNEL)
                    .setSmallIcon(applicationInfo.icon)
                    .setContentTitle(title)
                    .setContentText(text)
                    .setContentIntent(open)
                    .setAutoCancel(true)
                    .build()
            )
        } catch (e: Exception) {
        }
    }

    // ---------------------------------------------------------------- from the app screens

    /** Runs a worker call for the UI, so only one engine talks to the Air at a time. */
    fun forward(method: String, args: Any?, result: MethodChannel.Result) {
        val w = worker
        if (w == null || !ready) {
            result.error("RELAY_OFF", "The relay is not running.", null)
            return
        }
        awake(60_000)
        w.invokeMethod(method, args, result)
    }

    private fun awake(millis: Long) {
        try {
            val pm = getSystemService(PowerManager::class.java)
            val lock = wakeLock ?: pm.newWakeLock(PowerManager.PARTIAL_WAKE_LOCK, "air_ring:relay").also {
                it.setReferenceCounted(false)
                wakeLock = it
            }
            lock.acquire(millis)
        } catch (e: Exception) {
        }
    }

    override fun onDestroy() {
        active = null
        ready = false
        handler.removeCallbacks(checkTask)
        stopListeningForCalls()
        try {
            worker?.invokeMethod("close", null)
        } catch (e: Exception) {
        }
        val e = engine
        val w = worker
        handler.postDelayed({
            w?.setMethodCallHandler(null)
            e?.destroy()
        }, 700)
        engine = null
        worker = null
        try {
            wakeLock?.let { if (it.isHeld) it.release() }
        } catch (ex: Exception) {
        }
        super.onDestroy()
    }

    companion object {
        private const val CHANNEL = "air_ring_relay"
        private const val NOTIFICATION_ID = 902
        private const val ALERT_CHANNEL = "air_ring_alerts"
        private const val ID_BATTERY = 903
        private const val ID_OFFLINE = 904
        private const val CHECK_MS = 10 * 60_000L
        private const val FIRST_CHECK_MS = 60_000L
        private val WHATSAPP = setOf("com.whatsapp", "com.whatsapp.w4b")
        const val WORKER_CHANNEL = "air_ring/worker"
        private const val STALE_MS = 45_000L
        private const val EXPIRY_MS = 60_000L

        @Volatile
        var active: RelayService? = null

        fun start(context: Context) {
            context.startForegroundService(Intent(context, RelayService::class.java))
        }

        fun stop(context: Context) {
            context.stopService(Intent(context, RelayService::class.java))
        }
    }
}
