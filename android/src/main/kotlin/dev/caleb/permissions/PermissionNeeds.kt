package dev.caleb.permissions

import android.os.Build

internal data class PermissionNeeds(
    val permissions: List<String>,
    val declared: List<String> = permissions,
)

internal object AndroidNames {
    const val CAMERA = "android.permission.CAMERA"
    const val RECORD_AUDIO = "android.permission.RECORD_AUDIO"
    const val COARSE_LOCATION = "android.permission.ACCESS_COARSE_LOCATION"
    const val FINE_LOCATION = "android.permission.ACCESS_FINE_LOCATION"
    const val BACKGROUND_LOCATION = "android.permission.ACCESS_BACKGROUND_LOCATION"
    const val READ_MEDIA_IMAGES = "android.permission.READ_MEDIA_IMAGES"
    const val READ_MEDIA_VIDEO = "android.permission.READ_MEDIA_VIDEO"
    const val READ_MEDIA_VISUAL_USER_SELECTED = "android.permission.READ_MEDIA_VISUAL_USER_SELECTED"
    const val READ_MEDIA_AUDIO = "android.permission.READ_MEDIA_AUDIO"
    const val READ_EXTERNAL_STORAGE = "android.permission.READ_EXTERNAL_STORAGE"
    const val WRITE_EXTERNAL_STORAGE = "android.permission.WRITE_EXTERNAL_STORAGE"
    const val POST_NOTIFICATIONS = "android.permission.POST_NOTIFICATIONS"
    const val READ_CONTACTS = "android.permission.READ_CONTACTS"
    const val READ_CALENDAR = "android.permission.READ_CALENDAR"
    const val WRITE_CALENDAR = "android.permission.WRITE_CALENDAR"
    const val BLUETOOTH_SCAN = "android.permission.BLUETOOTH_SCAN"
    const val BLUETOOTH_CONNECT = "android.permission.BLUETOOTH_CONNECT"
    const val BLUETOOTH_ADVERTISE = "android.permission.BLUETOOTH_ADVERTISE"
    const val ACTIVITY_RECOGNITION = "android.permission.ACTIVITY_RECOGNITION"
    const val USE_BIOMETRIC = "android.permission.USE_BIOMETRIC"
    const val SCHEDULE_EXACT_ALARM = "android.permission.SCHEDULE_EXACT_ALARM"
}

internal object PermissionNeedsTable {
    private val kinds = listOf(
        "camera", "microphone", "location", "photos", "savePhotos", "audioFiles", "notifications",
        "contacts", "calendar", "bluetooth", "motion", "biometrics", "exactAlarm",
    )

    fun all(sdk: Int = Build.VERSION.SDK_INT): List<String> = kinds.flatMap {
        of(it, isPrecise = true, uses = listOf("scan", "connect", "advertise"), sdk = sdk)?.permissions.orEmpty()
    }.distinct()

    fun of(
        kind: String,
        isPrecise: Boolean = false,
        isWriteOnly: Boolean = false,
        uses: List<String> = listOf("scan", "connect"),
        sdk: Int = Build.VERSION.SDK_INT,
    ): PermissionNeeds? = when (kind) {
        "camera" -> PermissionNeeds(listOf(AndroidNames.CAMERA))
        "microphone" -> PermissionNeeds(listOf(AndroidNames.RECORD_AUDIO))
        "location" -> PermissionNeeds(
            if (isPrecise) {
                listOf(AndroidNames.COARSE_LOCATION, AndroidNames.FINE_LOCATION)
            } else {
                listOf(AndroidNames.COARSE_LOCATION)
            },
        )
        "photos" -> when {
            sdk >= 34 -> PermissionNeeds(
                listOf(
                    AndroidNames.READ_MEDIA_IMAGES,
                    AndroidNames.READ_MEDIA_VIDEO,
                    AndroidNames.READ_MEDIA_VISUAL_USER_SELECTED,
                ),
            )
            sdk >= 33 -> PermissionNeeds(listOf(AndroidNames.READ_MEDIA_IMAGES, AndroidNames.READ_MEDIA_VIDEO))
            else -> PermissionNeeds(listOf(AndroidNames.READ_EXTERNAL_STORAGE))
        }
        "savePhotos" -> if (sdk <= 28) PermissionNeeds(listOf(AndroidNames.WRITE_EXTERNAL_STORAGE)) else PermissionNeeds(emptyList())
        "audioFiles" -> if (sdk >= 33) {
            PermissionNeeds(listOf(AndroidNames.READ_MEDIA_AUDIO))
        } else {
            PermissionNeeds(listOf(AndroidNames.READ_EXTERNAL_STORAGE))
        }
        "notifications" -> if (sdk >= 33) PermissionNeeds(listOf(AndroidNames.POST_NOTIFICATIONS)) else PermissionNeeds(emptyList())
        "contacts" -> PermissionNeeds(listOf(AndroidNames.READ_CONTACTS))
        "calendar" -> if (isWriteOnly) {
            PermissionNeeds(listOf(AndroidNames.WRITE_CALENDAR))
        } else {
            PermissionNeeds(listOf(AndroidNames.READ_CALENDAR, AndroidNames.WRITE_CALENDAR))
        }
        "bluetooth" -> if (sdk >= 31) {
            PermissionNeeds(
                uses.mapNotNull {
                    when (it) {
                        "scan" -> AndroidNames.BLUETOOTH_SCAN
                        "connect" -> AndroidNames.BLUETOOTH_CONNECT
                        "advertise" -> AndroidNames.BLUETOOTH_ADVERTISE
                        else -> null
                    }
                },
            )
        } else if (uses.contains("scan")) {
            PermissionNeeds(listOf(AndroidNames.FINE_LOCATION))
        } else {
            PermissionNeeds(emptyList())
        }
        "motion" -> if (sdk >= 29) PermissionNeeds(listOf(AndroidNames.ACTIVITY_RECOGNITION)) else PermissionNeeds(emptyList())
        "biometrics" -> if (sdk >= 28) {
            PermissionNeeds(emptyList(), declared = listOf(AndroidNames.USE_BIOMETRIC))
        } else {
            PermissionNeeds(emptyList())
        }
        "exactAlarm" -> if (sdk >= 31) {
            PermissionNeeds(emptyList(), declared = listOf(AndroidNames.SCHEDULE_EXACT_ALARM))
        } else {
            PermissionNeeds(emptyList())
        }
        else -> null
    }
}
