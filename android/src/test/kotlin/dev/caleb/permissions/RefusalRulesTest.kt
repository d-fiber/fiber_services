package dev.caleb.permissions

import dev.caleb.permissions.bridge.PermissionStatusMessage
import kotlin.test.Test
import kotlin.test.assertEquals
import kotlin.test.assertFalse
import kotlin.test.assertTrue

internal class RefusalRulesTest {
    private fun afterAsk(
        previous: AskOutcome?,
        isGranted: Boolean = false,
        wasRationaleShown: Boolean = false,
        isRationaleShown: Boolean = false,
        isDialogShown: Boolean = true,
    ): AskOutcome? = RefusalRules.merged(
        previous,
        RefusalRules.outcome(
            isGranted = isGranted,
            wasRationaleShown = wasRationaleShown,
            isRationaleShown = isRationaleShown,
            isDialogShown = isDialogShown,
        ),
    )

    @Test
    fun status_isNotDeterminedBeforeAnyRequest() {
        val status = RefusalRules.status(listOf(null), isRationaleShown = false)

        assertEquals(PermissionStatusMessage.NOT_DETERMINED, status)
    }

    @Test
    fun status_staysNotDeterminedAfterADialogDismissedWithoutAnswer() {
        val outcome = afterAsk(previous = null)

        val status = RefusalRules.status(listOf(outcome), isRationaleShown = false)

        assertEquals(AskOutcome.DISMISSED, outcome)
        assertEquals(PermissionStatusMessage.NOT_DETERMINED, status)
    }

    @Test
    fun status_staysNotDeterminedAfterTwoDismissedDialogs() {
        val first = afterAsk(previous = null)

        val second = afterAsk(previous = first)

        assertEquals(PermissionStatusMessage.NOT_DETERMINED, RefusalRules.status(listOf(second), isRationaleShown = false))
    }

    @Test
    fun status_isDeniedAfterAFirstRefusal() {
        val outcome = afterAsk(previous = null, isRationaleShown = true)

        val status = RefusalRules.status(listOf(outcome), isRationaleShown = true)

        assertEquals(AskOutcome.ANSWERED, outcome)
        assertEquals(PermissionStatusMessage.DENIED, status)
    }

    @Test
    fun status_isPermanentlyDeniedAfterASecondRefusal() {
        val first = afterAsk(previous = null, isRationaleShown = true)

        val second = afterAsk(previous = first, wasRationaleShown = true)

        assertEquals(AskOutcome.FIXED, second)
        assertEquals(PermissionStatusMessage.PERMANENTLY_DENIED, RefusalRules.status(listOf(second), isRationaleShown = false))
    }

    @Test
    fun status_isPermanentlyDeniedWhenTheSystemAnswersWithoutADialog() {
        val outcome = afterAsk(previous = null, isDialogShown = false)

        val status = RefusalRules.status(listOf(outcome), isRationaleShown = false)

        assertEquals(PermissionStatusMessage.PERMANENTLY_DENIED, status)
    }

    @Test
    fun status_staysDeniedWhenTheSecondDialogIsDismissed() {
        val first = afterAsk(previous = null, isRationaleShown = true)

        val second = afterAsk(previous = first, wasRationaleShown = true, isRationaleShown = true)

        assertEquals(PermissionStatusMessage.DENIED, RefusalRules.status(listOf(second), isRationaleShown = true))
    }

    @Test
    fun status_isDeniedWhenARefusalWasAnsweredButTheRationaleIsGone() {
        val status = RefusalRules.status(listOf(AskOutcome.ANSWERED), isRationaleShown = false)

        assertEquals(PermissionStatusMessage.DENIED, status)
    }

    @Test
    fun status_isDeniedWhenTheRationaleIsBackAfterAPermanentRefusal() {
        val status = RefusalRules.status(listOf(AskOutcome.FIXED), isRationaleShown = true)

        assertEquals(PermissionStatusMessage.DENIED, status)
    }

    @Test
    fun status_isDeniedWhenOnlySomePermissionsOfAKindAreFixed() {
        val status = RefusalRules.status(listOf(AskOutcome.FIXED, AskOutcome.DISMISSED), isRationaleShown = false)

        assertEquals(PermissionStatusMessage.DENIED, status)
    }

    @Test
    fun status_isPermanentlyDeniedWhenEveryPermissionOfAKindIsFixed() {
        val status = RefusalRules.status(listOf(AskOutcome.FIXED, AskOutcome.FIXED), isRationaleShown = false)

        assertEquals(PermissionStatusMessage.PERMANENTLY_DENIED, status)
    }

    @Test
    fun outcome_isAnsweredWhenGranted() {
        val outcome = afterAsk(previous = AskOutcome.FIXED, isGranted = true, isDialogShown = false)

        assertEquals(AskOutcome.ANSWERED, outcome)
    }

    @Test
    fun merged_makesAFixedRefusalAskableWhenADialogShowsAgain() {
        val outcome = afterAsk(previous = AskOutcome.FIXED)

        assertEquals(AskOutcome.ANSWERED, outcome)
        assertEquals(PermissionStatusMessage.DENIED, RefusalRules.status(listOf(outcome), isRationaleShown = false))
    }

    @Test
    fun merged_keepsThePreviousOutcomeWhenTheRequestWasInterrupted() {
        val outcome = RefusalRules.merged(AskOutcome.FIXED, null)

        assertEquals(AskOutcome.FIXED, outcome)
    }

    @Test
    fun isDialogShown_isTrueWhenTheWindowLostTheFocus() {
        assertTrue(RefusalRules.isDialogShown(elapsedMillis = 10, isFocusLost = true))
    }

    @Test
    fun isDialogShown_isTrueForAnAnswerSlowerThanAPerson() {
        assertTrue(RefusalRules.isDialogShown(elapsedMillis = RefusalRules.QUICK_ANSWER_MILLIS, isFocusLost = false))
    }

    @Test
    fun isDialogShown_isFalseForAQuickAnswerWithoutFocusLost() {
        assertFalse(RefusalRules.isDialogShown(elapsedMillis = 40, isFocusLost = false))
    }
}
