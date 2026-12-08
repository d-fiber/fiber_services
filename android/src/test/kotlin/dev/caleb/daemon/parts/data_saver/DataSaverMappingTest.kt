package dev.caleb.daemon.parts.data_saver

import android.net.ConnectivityManager
import kotlin.test.Test
import kotlin.test.assertFalse
import kotlin.test.assertNull
import kotlin.test.assertTrue

internal class DataSaverMappingTest {
    @Test
    fun dataSaverOf_mapsTheRestrictBackgroundStatus() {
        assertFalse(dataSaverOf(ConnectivityManager.RESTRICT_BACKGROUND_STATUS_DISABLED)!!)
        assertTrue(dataSaverOf(ConnectivityManager.RESTRICT_BACKGROUND_STATUS_ENABLED)!!)
        assertTrue(dataSaverOf(ConnectivityManager.RESTRICT_BACKGROUND_STATUS_WHITELISTED)!!)
        assertNull(dataSaverOf(-1))
    }
}
