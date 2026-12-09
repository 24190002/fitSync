package com.example.air_ring

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.provider.Settings
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterFragmentActivity() {

    private val pending = HashMap<Int, MethodChannel.Result>()

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "air_ring/native")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "status" -> result.success(
                        mapOf(
                            "notificationAccess" to hasNotificationAccess(),
                            "relayRunning" to (RelayService.active != null),
                            "bluetooth" to granted(Manifest.permission.BLUETOOTH_CONNECT, 31),
                            "postNotifications" to granted(Manifest.permission.POST_NOTIFICATIONS, 33),
                            "phone" to granted(Manifest.permission.READ_PHONE_STATE, 1),
                            "history" to RelayHistory.read(this),
                            "buzzesToday" to RelayHistory.today(this),
                        )
                    )
                    "openNotificationAccess" -> {
                        startActivity(Intent(Settings.ACTION_NOTIFICATION_LISTENER_SETTINGS))
                        result.success(null)
                    }
                    "requestPermission" -> requestPermission(call.argument<String>("kind") ?: "", result)
                    "startRelay" -> {
                        try {
                            RelayService.start(this)
                            result.success(true)
                        } catch (e: Exception) {
                            result.error("START_FAILED", e.message, null)
                        }
                    }
                    "stopRelay" -> {
                        RelayService.stop(this)
                        result.success(true)
                    }
                    "installedApps" -> result.success(installedApps())
                    "worker" -> {
                        val method = call.argument<String>("method") ?: ""
                        val args = call.argument<Any>("args")
                        val service = RelayService.active
                        if (service == null) result.error("RELAY_OFF", "The relay is not running.", null)
                        else service.forward(method, args, result)
                    }
                    else -> result.notImplemented()
                }
            }
    }

    private fun granted(permission: String, minSdk: Int): Boolean {
        if (Build.VERSION.SDK_INT < minSdk) return true
        return checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED
    }

    private fun hasNotificationAccess(): Boolean {
        val flat = Settings.Secure.getString(contentResolver, "enabled_notification_listeners")
        return flat != null && flat.contains(packageName)
    }

    private fun requestPermission(kind: String, result: MethodChannel.Result) {
        val (permission, minSdk, code) = when (kind) {
            "bluetooth" -> Triple(Manifest.permission.BLUETOOTH_CONNECT, 31, 7001)
            "notifications" -> Triple(Manifest.permission.POST_NOTIFICATIONS, 33, 7002)
            "phone" -> Triple(Manifest.permission.READ_PHONE_STATE, 1, 7003)
            else -> {
                result.error("UNKNOWN", "Unknown permission $kind", null)
                return
            }
        }
        if (granted(permission, minSdk)) {
            result.success(true)
            return
        }
        pending.remove(code)?.success(false)
        pending[code] = result
        requestPermissions(arrayOf(permission), code)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        val ok = grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED
        pending.remove(requestCode)?.success(ok)
    }

    private fun installedApps(): List<Map<String, String>> {
        val intent = Intent(Intent.ACTION_MAIN).addCategory(Intent.CATEGORY_LAUNCHER)
        val seen = HashSet<String>()
        val apps = ArrayList<Map<String, String>>()
        for (info in packageManager.queryIntentActivities(intent, 0)) {
            val pkg = info.activityInfo.packageName
            if (pkg == packageName || !seen.add(pkg)) continue
            apps.add(mapOf("package" to pkg, "label" to info.loadLabel(packageManager).toString()))
        }
        apps.sortBy { it["label"]!!.lowercase() }
        return apps
    }
}
