package dev.caleb.jobs

import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager

internal object DeviceConditions {
    private const val LOW_BATTERY_PERCENT = 15
    private const val LOW_STORAGE_PERCENT = 5

    fun read(context: Context): Int {
        val connectivity = context.getSystemService(ConnectivityManager::class.java)
        val capabilities = connectivity?.getNetworkCapabilities(connectivity.activeNetwork)
        val battery = context.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
        val folder = context.filesDir
        return maskOf(
            isOnline = capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true,
            isUnmetered = capabilities?.hasCapability(NetworkCapabilities.NET_CAPABILITY_NOT_METERED) == true,
            plugged = battery?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0,
            level = battery?.getIntExtra(BatteryManager.EXTRA_LEVEL, -1) ?: -1,
            scale = battery?.getIntExtra(BatteryManager.EXTRA_SCALE, -1) ?: -1,
            freeBytes = folder.usableSpace,
            totalBytes = folder.totalSpace,
        )
    }

    fun maskOf(
        isOnline: Boolean,
        isUnmetered: Boolean,
        plugged: Int,
        level: Int,
        scale: Int,
        freeBytes: Long,
        totalBytes: Long,
    ): Int {
        val isCharging = plugged != 0
        val isBatteryLow = !isCharging && level >= 0 && scale > 0 && level * 100 <= scale * LOW_BATTERY_PERCENT
        val isStorageLow = totalBytes > 0 && freeBytes * 100 <= totalBytes * LOW_STORAGE_PERCENT
        var mask = 0
        if (isOnline) mask = mask or Requirements.NETWORK
        if (isOnline && isUnmetered) mask = mask or Requirements.UNMETERED_NETWORK
        if (isCharging) mask = mask or Requirements.CHARGING
        if (!isBatteryLow) mask = mask or Requirements.BATTERY_NOT_LOW
        if (!isStorageLow) mask = mask or Requirements.STORAGE_NOT_LOW
        return mask
    }
}
