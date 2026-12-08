package dev.caleb.daemon.parts.peripherals

import android.content.Context
import android.hardware.input.InputManager
import android.os.Handler
import android.os.Looper
import android.view.InputDevice
import dev.caleb.daemon.bridge.PeripheralsMessage

internal class PeripheralsObserver(
    context: Context,
    private val onChange: () -> Unit,
) {
    private val input = context.getSystemService(Context.INPUT_SERVICE) as? InputManager
    private val mainHandler = Handler(Looper.getMainLooper())
    private var listener: InputManager.InputDeviceListener? = null

    fun current(): PeripheralsMessage = peripheralsMessageOf(inputDevices())

    fun start() {
        val manager = input ?: return
        if (listener != null) return
        val created = object : InputManager.InputDeviceListener {
            override fun onInputDeviceAdded(deviceId: Int) = changed(this)

            override fun onInputDeviceRemoved(deviceId: Int) = changed(this)

            override fun onInputDeviceChanged(deviceId: Int) = changed(this)
        }
        listener = created
        try {
            manager.registerInputDeviceListener(created, mainHandler)
        } catch (error: RuntimeException) {
            listener = null
        }
    }

    fun stop() {
        val registered = listener ?: return
        listener = null
        try {
            input?.unregisterInputDeviceListener(registered)
        } catch (error: RuntimeException) {
        }
    }

    private fun changed(owner: InputManager.InputDeviceListener) {
        if (listener === owner) onChange()
    }

    private fun inputDevices(): List<InputTraits> {
        val manager = input ?: return emptyList()
        return try {
            manager.inputDeviceIds.toList().mapNotNull { id ->
                manager.getInputDevice(id)?.let { device ->
                    InputTraits(
                        sources = device.sources,
                        keyboardType = device.keyboardType,
                        isVirtual = device.isVirtual,
                    )
                }
            }
        } catch (error: RuntimeException) {
            emptyList()
        }
    }
}

internal data class InputTraits(
    val sources: Int,
    val keyboardType: Int,
    val isVirtual: Boolean,
)

internal fun peripheralsMessageOf(devices: List<InputTraits>): PeripheralsMessage {
    val physical = devices.filterNot(InputTraits::isVirtual)
    return PeripheralsMessage(
        hasKeyboard = physical.any { it.keyboardType == InputDevice.KEYBOARD_TYPE_ALPHABETIC },
        hasMouse = physical.any {
            it.hasSource(InputDevice.SOURCE_MOUSE) || it.hasSource(InputDevice.SOURCE_TOUCHPAD)
        },
        hasGamepad = physical.any {
            it.hasSource(InputDevice.SOURCE_GAMEPAD) || it.hasSource(InputDevice.SOURCE_JOYSTICK)
        },
    )
}

private fun InputTraits.hasSource(source: Int): Boolean = (sources and source) == source
