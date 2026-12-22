package dev.caleb.jobs

import android.content.Context
import android.content.SharedPreferences

internal class WakeSettings(context: Context) : MaskStore {
    private val preferences: SharedPreferences =
        context.applicationContext.getSharedPreferences(FILE, Context.MODE_PRIVATE)

    val entryPoint: EntryPoint?
        get() {
            val library = preferences.getString(LIBRARY, null) ?: return null
            val name = preferences.getString(NAME, null) ?: return null
            return EntryPoint(library, name, preferences.getString(DIAGNOSTICS, null))
        }

    fun saveEntryPoint(entryPoint: EntryPoint) {
        preferences.edit()
            .putString(LIBRARY, entryPoint.library)
            .putString(NAME, entryPoint.name)
            .putString(DIAGNOSTICS, entryPoint.diagnostics)
            .apply()
    }

    override fun read(): Set<Int> =
        preferences.getStringSet(MASKS, emptySet()).orEmpty().mapNotNull { it.toIntOrNull() }.toSet()

    override fun write(masks: Set<Int>) {
        preferences.edit().putStringSet(MASKS, masks.map { it.toString() }.toSet()).apply()
    }

    data class EntryPoint(val library: String, val name: String, val diagnostics: String? = null)

    private companion object {
        const val FILE = "fiber_services.jobs"
        const val LIBRARY = "library"
        const val NAME = "name"
        const val DIAGNOSTICS = "diagnostics"
        const val MASKS = "masks"
    }
}
