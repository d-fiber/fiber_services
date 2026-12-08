package dev.caleb.daemon.parts.peripherals

import android.view.InputDevice
import dev.caleb.daemon.bridge.PeripheralsMessage
import kotlin.test.Test
import kotlin.test.assertEquals

internal class PeripheralsMappingTest {
    @Test
    fun peripheralsMessageOf_ignoresTheVirtualDevices() {
        val devices = listOf(
            InputTraits(InputDevice.SOURCE_KEYBOARD, InputDevice.KEYBOARD_TYPE_ALPHABETIC, isVirtual = true),
            InputTraits(InputDevice.SOURCE_MOUSE, InputDevice.KEYBOARD_TYPE_NONE, isVirtual = false),
        )

        assertEquals(
            PeripheralsMessage(hasKeyboard = false, hasMouse = true, hasGamepad = false),
            peripheralsMessageOf(devices),
        )
    }
}
