package dev.caleb.daemon.core

import android.app.Activity
import android.app.ActivityManager
import android.app.Application
import android.content.Context
import android.os.Bundle

internal class AppVisibility(
    context: Context,
    private val onChange: (Boolean) -> Unit,
) {
    private val application = context.applicationContext as? Application
    private var callbacks: Application.ActivityLifecycleCallbacks? = null
    private var startedActivities = 0

    val isVisible: Boolean
        get() = application == null || startedActivities > 0

    fun start() {
        val app = application ?: return
        if (callbacks != null) return
        val created = Callbacks()
        callbacks = created
        startedActivities = if (isProcessVisible()) 1 else 0
        app.registerActivityLifecycleCallbacks(created)
    }

    fun stop() {
        val registered = callbacks ?: return
        callbacks = null
        startedActivities = 0
        application?.unregisterActivityLifecycleCallbacks(registered)
    }

    private inner class Callbacks : Application.ActivityLifecycleCallbacks {
        override fun onActivityStarted(activity: Activity) {
            if (callbacks !== this) return
            startedActivities += 1
            if (startedActivities == 1) onChange(true)
        }

        override fun onActivityStopped(activity: Activity) {
            if (callbacks !== this || startedActivities == 0) return
            startedActivities -= 1
            if (startedActivities == 0) onChange(false)
        }

        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit

        override fun onActivityResumed(activity: Activity) = Unit

        override fun onActivityPaused(activity: Activity) = Unit

        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit

        override fun onActivityDestroyed(activity: Activity) = Unit
    }
}

private fun isProcessVisible(): Boolean = try {
    val info = ActivityManager.RunningAppProcessInfo()
    ActivityManager.getMyMemoryState(info)
    info.importance <= ActivityManager.RunningAppProcessInfo.IMPORTANCE_VISIBLE
} catch (error: RuntimeException) {
    true
}
