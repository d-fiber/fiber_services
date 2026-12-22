package dev.caleb.permissions

import android.content.SharedPreferences

internal class AskedStore(private val preferences: SharedPreferences) {
    fun outcomeOf(permission: String): AskOutcome? = when (val value = preferences.all[permission]) {
        is String -> AskOutcome.entries.firstOrNull { it.name == value }
        is Boolean -> if (value) AskOutcome.ANSWERED else null
        else -> null
    }

    fun record(outcomes: Map<String, AskOutcome?>) {
        val editor = preferences.edit()
        for ((permission, outcome) in outcomes) {
            val merged = RefusalRules.merged(outcomeOf(permission), outcome) ?: continue
            editor.putString(permission, merged.name)
        }
        editor.apply()
    }

    fun reopen(permissions: List<String>) {
        val editor = preferences.edit()
        for (permission in permissions) {
            if (outcomeOf(permission) == AskOutcome.FIXED) editor.putString(permission, AskOutcome.ANSWERED.name)
        }
        editor.apply()
    }
}
