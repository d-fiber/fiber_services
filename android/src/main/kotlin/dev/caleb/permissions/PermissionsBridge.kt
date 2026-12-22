package dev.caleb.permissions

import android.app.Activity
import android.app.AlarmManager
import android.app.Application
import android.app.NotificationManager
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.provider.Settings
import android.view.ViewTreeObserver
import dev.caleb.permissions.bridge.PermissionRequestMessage
import dev.caleb.permissions.bridge.PermissionStateMessage
import dev.caleb.permissions.bridge.PermissionStatusMessage
import dev.caleb.permissions.bridge.PermissionsFlutterApi
import dev.caleb.permissions.bridge.PermissionsHostApi
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.PluginRegistry
import kotlinx.coroutines.CancellableContinuation
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume

internal class PermissionsBridge(
    private val context: Context,
    messenger: BinaryMessenger,
    private val scope: CoroutineScope,
) : PermissionsHostApi, PluginRegistry.RequestPermissionsResultListener {
    private val flutter = PermissionsFlutterApi(messenger)
    private val asked = AskedStore(context.getSharedPreferences("dev.caleb.permissions", Context.MODE_PRIVATE))
    private val pending = mutableMapOf<Int, CancellableContinuation<Boolean>>()
    private val resumeWaiters = mutableListOf<CancellableContinuation<Unit>>()
    private var nextCode = REQUEST_CODE
    private var followed: List<String> = emptyList()
    private val sent = mutableMapOf<String, PermissionStateMessage>()
    private var callbacks: Application.ActivityLifecycleCallbacks? = null

    var activity: Activity? = null
        set(value) {
            val previous = field
            if (previous != null) {
                callbacks?.let { previous.application.unregisterActivityLifecycleCallbacks(it) }
                callbacks = null
                releaseAll()
            }
            field = value
            if (value != null) {
                val created = Callbacks(value)
                value.application.registerActivityLifecycleCallbacks(created)
                callbacks = created
            }
        }

    override suspend fun read(kind: String): PermissionStateMessage = stateOf(kind)

    override suspend fun request(request: PermissionRequestMessage): PermissionStateMessage {
        val kind = request.kind
        val needs = PermissionNeedsTable.of(
            kind,
            isPrecise = request.isPrecise,
            isWriteOnly = request.isWriteOnly,
            uses = request.uses,
        ) ?: return stateOf(kind)
        if (!isDeclared(needs.declared) || (request.isAlways && !isAlwaysDeclared())) {
            return stateOf(kind).copy(isSetUp = false)
        }
        val current = activity ?: return stateOf(kind)
        when (kind) {
            "exactAlarm" -> if (Build.VERSION.SDK_INT >= 31 && !canScheduleExactAlarms()) {
                openAndWait(current, exactAlarmIntent())
            }
            else -> {
                val missing = needs.permissions.filter { !isGranted(it) }
                if (missing.isNotEmpty()) ask(current, missing)
                if (kind == "location" && request.isAlways && Build.VERSION.SDK_INT >= 29 &&
                    isGranted(AndroidNames.COARSE_LOCATION) && !isGranted(AndroidNames.BACKGROUND_LOCATION)
                ) {
                    ask(current, listOf(AndroidNames.BACKGROUND_LOCATION))
                }
            }
        }
        return stateOf(kind, isWriteOnly = request.isWriteOnly)
    }

    override suspend fun selectMore(kind: String): PermissionStateMessage {
        val current = activity
        if (kind == "photos" && Build.VERSION.SDK_INT >= 34 && current != null) {
            ask(current, PermissionNeedsTable.of(kind)?.permissions.orEmpty())
        }
        return stateOf(kind)
    }

    override suspend fun openSettings(kind: String?): Boolean {
        asked.reopen(
            if (kind == null) {
                PermissionNeedsTable.all()
            } else {
                PermissionNeedsTable.of(kind)?.permissions.orEmpty()
            },
        )
        val intent = when {
            kind == "notifications" && Build.VERSION.SDK_INT >= 26 ->
                Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS)
                    .putExtra(Settings.EXTRA_APP_PACKAGE, context.packageName)
            kind == "exactAlarm" && Build.VERSION.SDK_INT >= 31 -> exactAlarmIntent()
            else -> Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", context.packageName, null))
        }
        val current = activity
        return try {
            if (current != null) {
                current.startActivity(intent)
            } else {
                context.startActivity(intent.addFlags(Intent.FLAG_ACTIVITY_NEW_TASK))
            }
            true
        } catch (error: Exception) {
            false
        }
    }

    override fun follow(kinds: List<String>) {
        followed = (followed + kinds).distinct()
        for (kind in kinds) {
            if (!sent.containsKey(kind)) sent[kind] = stateOf(kind)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ): Boolean {
        val continuation = pending.remove(requestCode) ?: return false
        if (continuation.isActive) continuation.resume(permissions.isNotEmpty() && grantResults.isNotEmpty())
        return true
    }

    fun release() {
        activity = null
    }

    private suspend fun ask(current: Activity, permissions: List<String>) {
        if (permissions.isEmpty()) return
        val before = permissions.map { current.shouldShowRequestPermissionRationale(it) }
        val focus = FocusWatch(current)
        val startedAt = SystemClock.elapsedRealtime()
        val code = nextCode
        nextCode = if (nextCode >= REQUEST_CODE + 999) REQUEST_CODE else nextCode + 1
        val isAnswered = suspendCancellableCoroutine { continuation ->
            pending[code] = continuation
            continuation.invokeOnCancellation { pending.remove(code) }
            current.requestPermissions(permissions.toTypedArray(), code)
        }
        val isDialogShown = RefusalRules.isDialogShown(SystemClock.elapsedRealtime() - startedAt, focus.stop())
        val now = activity ?: current
        asked.record(
            permissions.mapIndexed { index, permission ->
                permission to if (isAnswered) {
                    RefusalRules.outcome(
                        isGranted = isGranted(permission),
                        wasRationaleShown = before[index],
                        isRationaleShown = now.shouldShowRequestPermissionRationale(permission),
                        isDialogShown = isDialogShown,
                    )
                } else {
                    AskOutcome.DISMISSED
                }
            }.toMap(),
        )
    }

    private suspend fun openAndWait(current: Activity, intent: Intent) {
        try {
            current.startActivity(intent)
        } catch (error: Exception) {
            return
        }
        suspendCancellableCoroutine { continuation ->
            resumeWaiters.add(continuation)
            continuation.invokeOnCancellation { resumeWaiters.remove(continuation) }
        }
    }

    private fun onResumed() {
        val waiters = resumeWaiters.toList()
        resumeWaiters.clear()
        for (waiter in waiters) if (waiter.isActive) waiter.resume(Unit)
        if (followed.isEmpty()) return
        val changed = followed.map { stateOf(it) }.filter { sent[it.kind] != it }
        if (changed.isEmpty()) return
        for (state in changed) sent[state.kind] = state
        scope.launch {
            try {
                flutter.changed(changed)
            } catch (error: Exception) {
                return@launch
            }
        }
    }

    private fun releaseAll() {
        val waiters = resumeWaiters.toList()
        val requests = pending.values.toList()
        resumeWaiters.clear()
        pending.clear()
        for (continuation in requests) if (continuation.isActive) continuation.resume(false)
        for (continuation in waiters) if (continuation.isActive) continuation.resume(Unit)
    }

    private fun stateOf(kind: String, isWriteOnly: Boolean = false): PermissionStateMessage {
        val needs = PermissionNeedsTable.of(kind, isWriteOnly = isWriteOnly)
            ?: return message(kind, PermissionStatusMessage.UNAVAILABLE, isSetUp = true)
        val isSetUp = isDeclared(needs.declared)
        return when (kind) {
            "location" -> {
                val isPrecise = isGranted(AndroidNames.FINE_LOCATION)
                val isAlways = Build.VERSION.SDK_INT < 29 || isGranted(AndroidNames.BACKGROUND_LOCATION)
                if (isGranted(AndroidNames.COARSE_LOCATION)) {
                    message(kind, PermissionStatusMessage.GRANTED, isSetUp = isSetUp, isPrecise = isPrecise, isAlways = isAlways)
                } else {
                    runtimeState(kind, listOf(AndroidNames.COARSE_LOCATION), isSetUp)
                }
            }
            "photos" -> when {
                needs.permissions.all { isGranted(it) } ||
                    (Build.VERSION.SDK_INT >= 34 && isGranted(AndroidNames.READ_MEDIA_IMAGES)) ->
                    message(kind, PermissionStatusMessage.GRANTED, isSetUp = isSetUp)
                Build.VERSION.SDK_INT >= 34 && isGranted(AndroidNames.READ_MEDIA_VISUAL_USER_SELECTED) ->
                    message(kind, PermissionStatusMessage.LIMITED, isSetUp = isSetUp)
                else -> runtimeState(kind, needs.permissions, isSetUp)
            }
            "calendar" -> when {
                isGranted(AndroidNames.READ_CALENDAR) && isGranted(AndroidNames.WRITE_CALENDAR) ->
                    message(kind, PermissionStatusMessage.GRANTED, isSetUp = isSetUp)
                isGranted(AndroidNames.WRITE_CALENDAR) ->
                    message(kind, PermissionStatusMessage.GRANTED, isSetUp = isSetUp, isWriteOnly = true)
                else -> runtimeState(kind, needs.permissions, isSetUp)
            }
            "notifications" -> {
                val isEnabled = context.getSystemService(NotificationManager::class.java)?.areNotificationsEnabled() ?: true
                when {
                    isEnabled && needs.permissions.all { isGranted(it) } ->
                        message(kind, PermissionStatusMessage.GRANTED, isSetUp = isSetUp)
                    needs.permissions.isEmpty() || needs.permissions.all { isGranted(it) } ->
                        message(kind, PermissionStatusMessage.PERMANENTLY_DENIED, isSetUp = isSetUp)
                    else -> runtimeState(kind, needs.permissions, isSetUp)
                }
            }
            "exactAlarm" -> if (Build.VERSION.SDK_INT < 31 || canScheduleExactAlarms()) {
                message(kind, PermissionStatusMessage.GRANTED, isSetUp = isSetUp)
            } else {
                message(kind, PermissionStatusMessage.DENIED, isSetUp = isSetUp)
            }
            else -> if (needs.permissions.all { isGranted(it) }) {
                message(kind, PermissionStatusMessage.GRANTED, isSetUp = isSetUp)
            } else {
                runtimeState(kind, needs.permissions, isSetUp)
            }
        }
    }

    private fun runtimeState(kind: String, permissions: List<String>, isSetUp: Boolean): PermissionStateMessage {
        val missing = permissions.filter { !isGranted(it) }
        val current = activity
        val isRationaleShown = current != null && missing.any { current.shouldShowRequestPermissionRationale(it) }
        val status = RefusalRules.status(missing.map { asked.outcomeOf(it) }, isRationaleShown)
        return message(kind, status, isSetUp = isSetUp, isRationaleNeeded = status == PermissionStatusMessage.DENIED)
    }

    private fun message(
        kind: String,
        status: PermissionStatusMessage,
        isSetUp: Boolean,
        isRationaleNeeded: Boolean = false,
        isPrecise: Boolean = false,
        isAlways: Boolean = false,
        isWriteOnly: Boolean = false,
    ) = PermissionStateMessage(
        kind = kind,
        status = status,
        isRationaleNeeded = isRationaleNeeded,
        isPrecise = isPrecise,
        isAlways = isAlways,
        isWriteOnly = isWriteOnly,
        isSetUp = isSetUp,
    )

    private fun isGranted(permission: String) =
        context.checkSelfPermission(permission) == PackageManager.PERMISSION_GRANTED

    private fun isAlwaysDeclared() = Build.VERSION.SDK_INT < 29 || isDeclared(listOf(AndroidNames.BACKGROUND_LOCATION))

    private fun isDeclared(permissions: List<String>): Boolean {
        if (permissions.isEmpty()) return true
        val requested = declaredPermissions()
        return permissions.all { requested.contains(it) }
    }

    private fun declaredPermissions(): List<String> {
        val info = if (Build.VERSION.SDK_INT >= 33) {
            context.packageManager.getPackageInfo(
                context.packageName,
                PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong()),
            )
        } else {
            @Suppress("DEPRECATION")
            context.packageManager.getPackageInfo(context.packageName, PackageManager.GET_PERMISSIONS)
        }
        return info.requestedPermissions?.toList().orEmpty()
    }

    private fun canScheduleExactAlarms(): Boolean =
        Build.VERSION.SDK_INT < 31 || context.getSystemService(AlarmManager::class.java)?.canScheduleExactAlarms() == true

    private fun exactAlarmIntent() =
        Intent(Settings.ACTION_REQUEST_SCHEDULE_EXACT_ALARM, Uri.fromParts("package", context.packageName, null))

    private class FocusWatch(activity: Activity) : ViewTreeObserver.OnWindowFocusChangeListener {
        private val observer = activity.window?.decorView?.viewTreeObserver?.takeIf { it.isAlive }
        private var isLost = false

        init {
            observer?.addOnWindowFocusChangeListener(this)
        }

        override fun onWindowFocusChanged(hasFocus: Boolean) {
            if (!hasFocus) isLost = true
        }

        fun stop(): Boolean {
            if (observer?.isAlive == true) observer.removeOnWindowFocusChangeListener(this)
            return isLost
        }
    }

    private inner class Callbacks(private val watched: Activity) : Application.ActivityLifecycleCallbacks {
        override fun onActivityResumed(activity: Activity) {
            if (activity === watched) onResumed()
        }

        override fun onActivityCreated(activity: Activity, savedInstanceState: Bundle?) = Unit

        override fun onActivityStarted(activity: Activity) = Unit

        override fun onActivityPaused(activity: Activity) = Unit

        override fun onActivityStopped(activity: Activity) = Unit

        override fun onActivitySaveInstanceState(activity: Activity, outState: Bundle) = Unit

        override fun onActivityDestroyed(activity: Activity) = Unit
    }

    private companion object {
        const val REQUEST_CODE = 24601
    }
}
