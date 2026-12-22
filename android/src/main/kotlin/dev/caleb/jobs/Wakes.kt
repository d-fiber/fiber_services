package dev.caleb.jobs

import android.content.Context

internal object Wakes {
    @Volatile
    private var planner: WakePlanner? = null

    fun planner(context: Context): WakePlanner =
        planner ?: synchronized(this) {
            planner ?: WakePlanner(WorkWakeQueue(context.applicationContext), WakeSettings(context)).also {
                planner = it
            }
        }
}
