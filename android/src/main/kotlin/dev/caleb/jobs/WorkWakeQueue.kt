package dev.caleb.jobs

import android.content.Context
import android.os.Build
import androidx.work.BackoffPolicy
import androidx.work.Constraints
import androidx.work.ExistingWorkPolicy
import androidx.work.NetworkType
import androidx.work.OneTimeWorkRequest
import androidx.work.OutOfQuotaPolicy
import androidx.work.WorkManager
import androidx.work.workDataOf
import java.util.concurrent.TimeUnit

internal class WorkWakeQueue(private val context: Context) : WakeQueue {
    override fun enqueue(request: WakeRequest, delayMillis: Long, isAfterRunning: Boolean) {
        val work = OneTimeWorkRequest.Builder(JobsWakeWorker::class.java)
            .setInputData(workDataOf(MASK to request.mask))
            .setConstraints(constraintsOf(request.mask))
            .setBackoffCriteria(BackoffPolicy.EXPONENTIAL, BACKOFF_SECONDS, TimeUnit.SECONDS)
            .addTag(TAG)
        if (request.isExpedited && delayMillis == 0L && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            work.setExpedited(OutOfQuotaPolicy.RUN_AS_NON_EXPEDITED_WORK_REQUEST)
        } else {
            work.setInitialDelay(delayMillis, TimeUnit.MILLISECONDS)
        }
        val policy = if (isAfterRunning) ExistingWorkPolicy.APPEND_OR_REPLACE else ExistingWorkPolicy.REPLACE
        WorkManager.getInstance(context).enqueueUniqueWork(nameOf(request.mask), policy, work.build())
    }

    override fun cancel(mask: Int) {
        WorkManager.getInstance(context).cancelUniqueWork(nameOf(mask))
    }

    companion object {
        const val MASK = "mask"
        const val TAG = "fiber_jobs.wake"
        private const val BACKOFF_SECONDS = 30L

        fun nameOf(mask: Int): String = "fiber_jobs.wake.$mask"

        fun constraintsOf(mask: Int): Constraints {
            val network = when {
                Requirements.has(mask, Requirements.UNMETERED_NETWORK) -> NetworkType.UNMETERED
                Requirements.has(mask, Requirements.NETWORK) -> NetworkType.CONNECTED
                else -> NetworkType.NOT_REQUIRED
            }
            return Constraints.Builder()
                .setRequiredNetworkType(network)
                .setRequiresCharging(Requirements.has(mask, Requirements.CHARGING))
                .setRequiresBatteryNotLow(Requirements.has(mask, Requirements.BATTERY_NOT_LOW))
                .setRequiresStorageNotLow(Requirements.has(mask, Requirements.STORAGE_NOT_LOW))
                .build()
        }
    }
}
