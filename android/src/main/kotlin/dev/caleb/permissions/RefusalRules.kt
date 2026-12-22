package dev.caleb.permissions

import dev.caleb.permissions.bridge.PermissionStatusMessage

internal enum class AskOutcome {
    DISMISSED,
    ANSWERED,
    FIXED,
}

internal object RefusalRules {
    const val QUICK_ANSWER_MILLIS = 300L

    fun outcome(
        isGranted: Boolean,
        wasRationaleShown: Boolean,
        isRationaleShown: Boolean,
        isDialogShown: Boolean,
    ): AskOutcome = when {
        isGranted || isRationaleShown -> AskOutcome.ANSWERED
        !isDialogShown -> AskOutcome.FIXED
        wasRationaleShown -> AskOutcome.FIXED
        else -> AskOutcome.DISMISSED
    }

    fun isDialogShown(elapsedMillis: Long, isFocusLost: Boolean): Boolean =
        isFocusLost || elapsedMillis >= QUICK_ANSWER_MILLIS

    fun status(outcomes: List<AskOutcome?>, isRationaleShown: Boolean): PermissionStatusMessage = when {
        isRationaleShown -> PermissionStatusMessage.DENIED
        outcomes.all { it == null || it == AskOutcome.DISMISSED } -> PermissionStatusMessage.NOT_DETERMINED
        outcomes.all { it == AskOutcome.FIXED } -> PermissionStatusMessage.PERMANENTLY_DENIED
        else -> PermissionStatusMessage.DENIED
    }

    fun merged(previous: AskOutcome?, current: AskOutcome?): AskOutcome? = when {
        current == null -> previous
        current == AskOutcome.DISMISSED && previous != null && previous != AskOutcome.DISMISSED -> AskOutcome.ANSWERED
        else -> current
    }
}
