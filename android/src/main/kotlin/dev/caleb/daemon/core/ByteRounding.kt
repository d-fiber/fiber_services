package dev.caleb.daemon.core

internal const val BYTE_GRANULARITY = 100L * 1024L * 1024L

internal fun roundedDownBytes(bytes: Long): Long {
    if (bytes <= 0L) return 0L
    return bytes - bytes % BYTE_GRANULARITY
}
