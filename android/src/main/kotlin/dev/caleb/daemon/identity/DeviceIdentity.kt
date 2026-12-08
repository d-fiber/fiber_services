package dev.caleb.daemon.identity

import android.content.Context
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.os.Build
import android.os.Vibrator
import android.os.VibratorManager
import dev.caleb.daemon.bridge.AppMessage
import dev.caleb.daemon.bridge.HardwareMessage
import dev.caleb.daemon.bridge.IdentityMessage

internal class DeviceIdentity(private val context: Context) {
    val message: IdentityMessage by lazy {
        IdentityMessage(app = appMessageOf(context), hardware = hardwareMessageOf(context))
    }
}

private fun appMessageOf(context: Context): AppMessage {
    val manager = context.packageManager
    val name = try {
        context.applicationInfo.loadLabel(manager).toString()
    } catch (error: RuntimeException) {
        ""
    }
    val info = packageInfoOf(context)
    return AppMessage(
        name = name,
        packageName = context.packageName,
        version = info?.versionName.orEmpty(),
        buildNumber = info?.let(::versionCodeOf)?.toString().orEmpty(),
    )
}

private fun packageInfoOf(context: Context): PackageInfo? = try {
    val manager = context.packageManager
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
        manager.getPackageInfo(context.packageName, PackageManager.PackageInfoFlags.of(0))
    } else {
        @Suppress("DEPRECATION")
        manager.getPackageInfo(context.packageName, 0)
    }
} catch (error: PackageManager.NameNotFoundException) {
    null
} catch (error: RuntimeException) {
    null
}

private fun versionCodeOf(info: PackageInfo): Long =
    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
        info.longVersionCode
    } else {
        @Suppress("DEPRECATION")
        info.versionCode.toLong()
    }

private fun hardwareMessageOf(context: Context): HardwareMessage = HardwareMessage(
    manufacturer = knownOrNull(Build.MANUFACTURER),
    model = knownOrNull(Build.MODEL),
    osName = "Android",
    osVersion = Build.VERSION.RELEASE.orEmpty(),
    hasHaptics = hasVibrator(context),
)

private fun hasVibrator(context: Context): Boolean {
    return try {
        val vibrator = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
            (context.getSystemService(Context.VIBRATOR_MANAGER_SERVICE) as? VibratorManager)?.defaultVibrator
        } else {
            @Suppress("DEPRECATION")
            context.getSystemService(Context.VIBRATOR_SERVICE) as? Vibrator
        }
        vibrator != null && vibrator.hasVibrator()
    } catch (error: RuntimeException) {
        false
    }
}

internal fun knownOrNull(value: String?): String? =
    value?.takeUnless { it.isBlank() || it == Build.UNKNOWN }
