package dev.caleb.daemon.core

import android.os.Handler
import android.os.Looper
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.RejectedExecutionException

internal object BackgroundWork {
    private val mainHandler = Handler(Looper.getMainLooper())

    private val executor: ExecutorService by lazy {
        Executors.newSingleThreadExecutor { runnable ->
            Thread(runnable, "fiber_services").apply {
                isDaemon = true
                priority = Thread.MIN_PRIORITY
            }
        }
    }

    fun <T> run(work: () -> T, onResult: (T) -> Unit) {
        try {
            executor.execute {
                val result = work()
                mainHandler.post { onResult(result) }
            }
        } catch (error: RejectedExecutionException) {
        }
    }
}
