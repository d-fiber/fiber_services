package dev.caleb.jobs

import android.content.Context
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel
import kotlinx.coroutines.CancellationException
import kotlinx.coroutines.CompletableDeferred
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.NonCancellable
import kotlinx.coroutines.sync.Mutex
import kotlinx.coroutines.sync.withLock
import kotlinx.coroutines.withContext
import kotlinx.coroutines.withTimeoutOrNull

internal object WakeHost {
    private const val TAG = "fiber_services"
    private const val READY_TIMEOUT_MILLIS = 30_000L
    private const val IDLE_MILLIS = 20_000L
    private const val EXPIRE_GRACE_MILLIS = 3_000L

    private val mutex = Mutex()
    private val main = Handler(Looper.getMainLooper())
    private var appChannel: MethodChannel? = null
    private var headless: FlutterEngine? = null
    private var headlessChannel: MethodChannel? = null
    private var headlessReady: CompletableDeferred<MethodChannel>? = null
    private val stopIdle = Runnable { destroyHeadless() }

    val isHeadlessRunning: Boolean
        get() = headless != null

    fun ready(channel: MethodChannel, isApp: Boolean) {
        if (isApp) {
            appChannel = channel
        } else {
            headlessChannel = channel
            headlessReady?.complete(channel)
        }
    }

    fun forget(channel: MethodChannel) {
        if (appChannel === channel) appChannel = null
        if (headlessChannel === channel) headlessChannel = null
    }

    suspend fun run(context: Context, wake: WakeMessage): WakeReport? = mutex.withLock {
        withContext(Dispatchers.Main) {
            main.removeCallbacks(stopIdle)
            try {
                val app = appChannel
                val report = if (app == null) null else runOn(app, wake)
                if (report != null && (report.isDrained || report.isPaused)) {
                    Log.i(TAG, "Wake ${wake.id} ran in the app.")
                    report
                } else {
                    val entryPoint = WakeSettings(context).entryPoint
                    if (entryPoint == null) {
                        Log.w(TAG, "Wake ${wake.id} has no entry point: the app was not opened since its install.")
                        null
                    } else {
                        val channel = headlessChannel ?: startHeadless(context, entryPoint)
                        if (channel == null) {
                            Log.w(TAG, "Wake ${wake.id} could not start ${entryPoint.name}.")
                            WakeReport.unavailable
                        } else {
                            runOn(channel, wake).also { Log.i(TAG, "Wake ${wake.id} ran in a background engine.") }
                        }
                    }
                }
            } finally {
                if (headless != null) main.postDelayed(stopIdle, IDLE_MILLIS)
            }
        }
    }

    private suspend fun runOn(channel: MethodChannel, wake: WakeMessage): WakeReport {
        val reply = CompletableDeferred<Any?>()
        channel.invokeMethod(
            "runWake",
            wake.toMap(),
            object : MethodChannel.Result {
                override fun success(result: Any?) {
                    reply.complete(result)
                }

                override fun error(errorCode: String, errorMessage: String?, errorDetails: Any?) {
                    reply.complete(null)
                }

                override fun notImplemented() {
                    reply.complete(null)
                }
            },
        )
        try {
            return WakeReport.of(reply.await())
        } catch (cancelled: CancellationException) {
            withContext(NonCancellable) {
                channel.invokeMethod("expireWake", wake.id)
                withTimeoutOrNull(EXPIRE_GRACE_MILLIS) { reply.await() }
            }
            throw cancelled
        }
    }

    private suspend fun startHeadless(context: Context, entryPoint: WakeSettings.EntryPoint): MethodChannel? {
        val ready = CompletableDeferred<MethodChannel>()
        headlessReady = ready
        val engine = FlutterEngine(context.applicationContext)
        headless = engine
        val loader = FlutterInjector.instance().flutterLoader()
        engine.dartExecutor.executeDartEntrypoint(
            DartExecutor.DartEntrypoint(loader.findAppBundlePath(), entryPoint.library, entryPoint.name),
        )
        val channel = withTimeoutOrNull(READY_TIMEOUT_MILLIS) { ready.await() }
        headlessReady = null
        if (channel == null) destroyHeadless()
        return channel
    }

    private fun destroyHeadless() {
        val engine = headless ?: return
        headless = null
        headlessChannel = null
        engine.destroy()
    }
}
