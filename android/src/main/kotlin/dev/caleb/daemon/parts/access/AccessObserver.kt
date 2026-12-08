package dev.caleb.daemon.parts.access

import android.app.Activity
import android.app.Application
import android.app.KeyguardManager
import android.app.NotificationManager
import android.content.Context
import android.os.Build
import android.os.Bundle
import dev.caleb.daemon.bridge.AccessMessage
import dev.caleb.daemon.core.SystemBroadcasts

internal class AccessObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val application = context.applicationContext as? Application
    private val notifications = context.getSystemService(Context.NOTIFICATION_SERVICE) as? NotificationManager
    private val keyguard = context.getSystemService(Context.KEYGUARD_SERVICE) as? KeyguardManager
    private val broadcasts = SystemBroadcasts(context, systemActions()) { onChange() }
    private var lifecycle: Application.ActivityLifecycleCallbacks? = null

    fun current(): AccessMessage? = try {
        AccessMessage(
            notificationsEnabled = notifications?.areNotificationsEnabled() ?: false,
            hasPasscode = keyguard?.isDeviceSecure ?: false,
        )
    } catch (error: RuntimeException) {
        null
    }

    fun start() {
        if (lifecycle != null) return
        val created = Lifecycle()
        lifecycle = created
        application?.registerActivityLifecycleCallbacks(created)
        broadcasts.start()
    }

    fun stop() {
        val registered = lifecycle ?: return
        lifecycle = null
        broadcasts.stop()
        application?.unregisterActivityLifecycleCallbacks(registered)
    }

    private inner class Lifecycle : Application.ActivityLifecycleCallbacks {
        override fun onActivityResumed(activity: Activity) {
            if (lifecycle === this) onChange()
        }

        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit

        override fun onActivityStarted(activity: Activity) = Unit

        override fun onActivityPaused(activity: Activity) = Unit

        override fun onActivityStopped(activity: Activity) = Unit

        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit

        override fun onActivityDestroyed(activity: Activity) = Unit
    }
}

private fun systemActions(): List<String> =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        listOf(NotificationManager.ACTION_APP_BLOCK_STATE_CHANGED)
    } else {
        emptyList()
    }
