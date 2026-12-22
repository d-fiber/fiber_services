package dev.caleb.jobs

import android.content.Context
import android.util.Log
import androidx.work.CoroutineWorker
import androidx.work.WorkerParameters

class JobsWakeWorker(context: Context, parameters: WorkerParameters) : CoroutineWorker(context, parameters) {
    override suspend fun doWork(): Result {
        val mask = inputData.getInt(WorkWakeQueue.MASK, 0)
        val planner = Wakes.planner(applicationContext)
        planner.startRunning(mask)
        var isPlanKept = false
        try {
            val wake = WakeMessage.startingAt(
                id = id.toString(),
                nowMillis = System.currentTimeMillis(),
                met = DeviceConditions.read(applicationContext),
                diagnostics = WakeSettings(applicationContext).entryPoint?.diagnostics,
            )
            val report = WakeHost.run(applicationContext, wake) ?: return Result.success()
            if (report.isPaused) {
                Log.i(TAG, "Wake $id found the jobs paused by the app.")
                return Result.success()
            }
            if (!report.isDrained) {
                Log.i(TAG, "Wake $id could not open the jobs and runs again later.")
                return Result.retry()
            }
            Log.i(TAG, "Wake $id drained, next wakes: ${report.wakes.size}.")
            planner.apply(report.wakes, System.currentTimeMillis())
            isPlanKept = true
            return Result.success()
        } finally {
            planner.finishRunning(mask, System.currentTimeMillis(), isPlanKept)
        }
    }

    private companion object {
        const val TAG = "fiber_services"
    }
}
