package com.example.air_ring

import android.content.Context
import org.json.JSONArray
import org.json.JSONObject
import java.util.Calendar

/** Rules saved by the Flutter screens (shared_preferences), read natively. */
class RelayRules(
    private val appPulses: Map<String, Int>,
    val labels: Map<String, String>,
    private val quietOn: Boolean,
    private val quietStart: Int,
    private val quietEnd: Int,
    val callsOn: Boolean,
    val callStyle: String,
    val alertsOn: Boolean,
) {
    fun pulsesFor(pkg: String): Int = appPulses[pkg] ?: 0

    fun inQuiet(): Boolean {
        if (!quietOn) return false
        val now = Calendar.getInstance()
        val m = now.get(Calendar.HOUR_OF_DAY) * 60 + now.get(Calendar.MINUTE)
        return if (quietStart <= quietEnd) m >= quietStart && m < quietEnd
        else m >= quietStart || m < quietEnd
    }

    companion object {
        private const val PREFS = "FlutterSharedPreferences"
        private const val KEY_RULES = "flutter.rules_v2"
        private const val KEY_RELAY_ON = "flutter.relay_on"

        fun read(context: Context): RelayRules {
            val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
            return try {
                parse(prefs.getString(KEY_RULES, null))
            } catch (e: Exception) {
                parse(null)
            }
        }

        fun relayWanted(context: Context): Boolean =
            context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getBoolean(KEY_RELAY_ON, false)

        private fun parse(raw: String?): RelayRules {
            val obj = if (raw == null) JSONObject() else JSONObject(raw)
            val pulses = HashMap<String, Int>()
            obj.optJSONObject("appPulses")?.let { o ->
                val keys = o.keys()
                while (keys.hasNext()) {
                    val k = keys.next()
                    pulses[k] = o.optInt(k, 0)
                }
            }
            val labels = HashMap<String, String>()
            obj.optJSONObject("appLabels")?.let { o ->
                val keys = o.keys()
                while (keys.hasNext()) {
                    val k = keys.next()
                    labels[k] = o.optString(k, k)
                }
            }
            return RelayRules(
                appPulses = pulses,
                labels = labels,
                quietOn = obj.optBoolean("quietOn", true),
                quietStart = obj.optInt("quietStart", 22 * 60),
                quietEnd = obj.optInt("quietEnd", 7 * 60),
                callsOn = obj.optBoolean("callsOn", true),
                callStyle = obj.optString("callStyle", "heartbeat"),
                alertsOn = obj.optBoolean("alertsOn", true),
            )
        }
    }
}

/** Metadata only: app name, pulses and time. Notification text is never stored. */
object RelayHistory {
    private const val PREFS = "air_ring_native"
    private const val KEY = "history"
    private const val KEY_DAY = "count_day"
    private const val KEY_COUNT = "count"

    private fun day(): String {
        val c = Calendar.getInstance()
        return "${c.get(Calendar.YEAR)}-${c.get(Calendar.DAY_OF_YEAR)}"
    }

    @Synchronized
    fun add(context: Context, pkg: String, label: String, pulses: Int, ok: Boolean, call: Boolean) {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        val old = try { JSONArray(prefs.getString(KEY, "[]")) } catch (e: Exception) { JSONArray() }
        val entry = JSONObject()
            .put("pkg", pkg)
            .put("app", label)
            .put("pulses", pulses)
            .put("ok", ok)
            .put("call", call)
            .put("at", System.currentTimeMillis())
        val out = JSONArray().put(entry)
        val keep = if (old.length() < 29) old.length() else 29
        for (i in 0 until keep) out.put(old.get(i))
        val sameDay = prefs.getString(KEY_DAY, "") == day()
        val count = if (sameDay) prefs.getInt(KEY_COUNT, 0) else 0
        val editor = prefs.edit()
            .putString(KEY, out.toString())
            .putString(KEY_DAY, day())
        editor.putInt(KEY_COUNT, if (ok) count + 1 else count)
        editor.apply()
    }

    fun read(context: Context): String =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, "[]") ?: "[]"

    fun today(context: Context): Int {
        val prefs = context.getSharedPreferences(PREFS, Context.MODE_PRIVATE)
        return if (prefs.getString(KEY_DAY, "") == day()) prefs.getInt(KEY_COUNT, 0) else 0
    }
}
