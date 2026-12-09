package com.example.air_ring

import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.graphics.Canvas
import android.os.Build
import android.os.PowerManager
import android.telephony.PhoneStateListener
import android.telephony.TelephonyCallback
import android.telephony.TelephonyManager
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream

class MainActivity : FlutterActivity() {
    private var legacyListener: PhoneStateListener? = null
    private var modernCallback: Any? = null

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        val messenger = flutterEngine.dartExecutor.binaryMessenger

        MethodChannel(messenger, "air_ring/system").setMethodCallHandler { call, result ->
            when (call.method) {
                "isScreenOn" -> {
                    val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
                    result.success(pm.isInteractive)
                }
                "getApps" -> result.success(listApps())
                "getIcon" -> {
                    val pkg = call.argument<String>("package")
                    if (pkg == null) result.success(null) else result.success(iconBytes(pkg))
                }
                else -> result.notImplemented()
            }
        }

        EventChannel(messenger, "air_ring/calls").setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    if (events != null) startCalls(events)
                }

                override fun onCancel(arguments: Any?) {
                    stopCalls()
                }
            }
        )
    }

    @Suppress("DEPRECATION")
    private fun listApps(): List<Map<String, String>> {
        val pm = packageManager
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val infos = if (Build.VERSION.SDK_INT >= 33) {
            pm.queryIntentActivities(intent, PackageManager.ResolveInfoFlags.of(0L))
        } else {
            pm.queryIntentActivities(intent, 0)
        }
        val seen = HashSet<String>()
        val out = ArrayList<Map<String, String>>()
        for (ri in infos) {
            val pkg = ri.activityInfo.packageName
            if (!seen.add(pkg)) continue
            out.add(mapOf("package" to pkg, "label" to ri.loadLabel(pm).toString()))
        }
        return out
    }

    private fun iconBytes(pkg: String): ByteArray? {
        return try {
            val d = packageManager.getApplicationIcon(pkg)
            val size = 96
            val bmp = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val c = Canvas(bmp)
            d.setBounds(0, 0, size, size)
            d.draw(c)
            val bos = ByteArrayOutputStream()
            bmp.compress(Bitmap.CompressFormat.PNG, 100, bos)
            bos.toByteArray()
        } catch (e: Exception) {
            null
        }
    }

    private fun callStateName(state: Int): String = when (state) {
        TelephonyManager.CALL_STATE_RINGING -> "ringing"
        TelephonyManager.CALL_STATE_OFFHOOK -> "offhook"
        else -> "idle"
    }

    private fun startCalls(events: EventChannel.EventSink) {
        stopCalls()
        try {
            val tm = getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
            if (Build.VERSION.SDK_INT >= 31) {
                val cb = object : TelephonyCallback(), TelephonyCallback.CallStateListener {
                    override fun onCallStateChanged(state: Int) {
                        events.success(callStateName(state))
                    }
                }
                modernCallback = cb
                tm.registerTelephonyCallback(mainExecutor, cb)
            } else {
                startLegacy(tm, events)
            }
        } catch (e: Exception) {
            events.error("calls", e.message, null)
        }
    }

    @Suppress("DEPRECATION")
    private fun startLegacy(tm: TelephonyManager, events: EventChannel.EventSink) {
        val l = object : PhoneStateListener() {
            @Deprecated("Deprecated in Java")
            override fun onCallStateChanged(state: Int, phoneNumber: String?) {
                events.success(callStateName(state))
            }
        }
        legacyListener = l
        tm.listen(l, PhoneStateListener.LISTEN_CALL_STATE)
    }

    @Suppress("DEPRECATION")
    private fun stopCalls() {
        try {
            val tm = getSystemService(Context.TELEPHONY_SERVICE) as TelephonyManager
            if (Build.VERSION.SDK_INT >= 31) {
                (modernCallback as? TelephonyCallback)?.let { tm.unregisterTelephonyCallback(it) }
            }
            legacyListener?.let { tm.listen(it, PhoneStateListener.LISTEN_NONE) }
        } catch (e: Exception) {
            // Nothing to undo.
        }
        modernCallback = null
        legacyListener = null
    }

    override fun onDestroy() {
        stopCalls()
        super.onDestroy()
    }
}
