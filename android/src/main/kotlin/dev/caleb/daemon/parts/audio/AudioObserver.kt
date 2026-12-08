package dev.caleb.daemon.parts.audio

import android.app.Activity
import android.app.Application
import android.content.Context
import android.media.AudioDeviceCallback
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import dev.caleb.daemon.bridge.AudioMessage

internal class AudioObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val audio = context.getSystemService(Context.AUDIO_SERVICE) as? AudioManager
    private val application = context.applicationContext as? Application
    private val mainHandler = Handler(Looper.getMainLooper())
    private var deviceCallback: AudioDeviceCallback? = null
    private var lifecycle: Application.ActivityLifecycleCallbacks? = null

    fun current(): AudioMessage? {
        val manager = audio ?: return null
        return try {
            val volume = manager.getStreamVolume(AudioManager.STREAM_MUSIC)
            val maxVolume = manager.getStreamMaxVolume(AudioManager.STREAM_MUSIC)
            AudioMessage(volume = audioVolumeOf(volume, maxVolume))
        } catch (error: RuntimeException) {
            null
        }
    }

    fun start() {
        val manager = audio ?: return
        if (lifecycle != null) return
        val resumed = Lifecycle()
        lifecycle = resumed
        application?.registerActivityLifecycleCallbacks(resumed)
        startDeviceCallback(manager)
    }

    fun stop() {
        val registeredLifecycle = lifecycle ?: return
        lifecycle = null
        application?.unregisterActivityLifecycleCallbacks(registeredLifecycle)
        deviceCallback?.let { registered ->
            try {
                audio?.unregisterAudioDeviceCallback(registered)
            } catch (error: RuntimeException) {
            }
        }
        deviceCallback = null
    }

    private fun startDeviceCallback(manager: AudioManager) {
        val created = object : AudioDeviceCallback() {
            override fun onAudioDevicesAdded(addedDevices: Array<out AudioDeviceInfo>) {
                if (deviceCallback === this) onChange()
            }

            override fun onAudioDevicesRemoved(removedDevices: Array<out AudioDeviceInfo>) {
                if (deviceCallback === this) onChange()
            }
        }
        deviceCallback = created
        try {
            manager.registerAudioDeviceCallback(created, mainHandler)
        } catch (error: RuntimeException) {
            deviceCallback = null
        }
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

internal fun audioVolumeOf(volume: Int, maxVolume: Int): Double {
    if (maxVolume <= 0) return 0.0
    return (volume.toDouble() / maxVolume).coerceIn(0.0, 1.0)
}
