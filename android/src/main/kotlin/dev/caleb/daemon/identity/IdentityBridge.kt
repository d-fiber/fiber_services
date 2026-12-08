package dev.caleb.daemon.identity

import android.content.Context
import dev.caleb.daemon.bridge.IdentityHostApi
import dev.caleb.daemon.bridge.IdentityMessage
import dev.caleb.daemon.core.DaemonPart
import io.flutter.plugin.common.BinaryMessenger

internal class IdentityBridge(
    context: Context,
    private val messenger: BinaryMessenger,
) : IdentityHostApi, DaemonPart {
    private val identity = DeviceIdentity(context)

    override fun read(): IdentityMessage = identity.message

    override fun setUp() = IdentityHostApi.setUp(messenger, this)

    override fun tearDown() = IdentityHostApi.setUp(messenger, null)
}
