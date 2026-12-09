package com.example.air_ring

import android.service.notification.NotificationListenerService
import android.service.notification.StatusBarNotification

/** Android hands every posted notification to this service once access is allowed. */
class RelayListener : NotificationListenerService() {

    override fun onListenerConnected() {
        connected = true
        // Resume what the user left switched on (after a reboot or an update).
        if (RelayRules.relayWanted(this) && RelayService.active == null) {
            try {
                RelayService.start(applicationContext)
            } catch (e: Exception) {
                // Android may refuse a background start; opening the app starts it.
            }
        }
    }

    override fun onListenerDisconnected() {
        connected = false
    }

    override fun onNotificationPosted(sbn: StatusBarNotification) {
        if (sbn.packageName == packageName) return
        RelayService.active?.onNotification(sbn)
    }

    override fun onNotificationRemoved(sbn: StatusBarNotification) {
        if (sbn.packageName == packageName) return
        RelayService.active?.onNotificationGone(sbn)
    }

    companion object {
        @Volatile
        var connected = false
    }
}
