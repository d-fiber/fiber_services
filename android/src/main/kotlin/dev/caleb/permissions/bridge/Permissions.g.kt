@file:Suppress("UNCHECKED_CAST", "ArrayInDataClass")

package dev.caleb.permissions.bridge

import android.util.Log
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MessageCodec
import io.flutter.plugin.common.StandardMessageCodec
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
private object PermissionsPigeonUtils {
  fun createConnectionError(channelName: String): PermissionsBridgeError {
    return PermissionsBridgeError("channel-error",  "Unable to establish connection on channel: '$channelName'.", "")  }

  fun wrapResult(result: Any?): List<Any?> {
    return listOf(result)
  }

  fun wrapError(exception: Throwable): List<Any?> {
    return if (exception is PermissionsBridgeError) {
      listOf(
        exception.code,
        exception.message,
        exception.details
      )
    } else {
      listOf(
        exception.javaClass.simpleName,
        exception.toString(),
        "Cause: " + exception.cause + ", Stacktrace: " + Log.getStackTraceString(exception)
      )
    }
  }
  fun doubleEquals(a: Double, b: Double): Boolean {
    return (if (a == 0.0) 0.0 else a) == (if (b == 0.0) 0.0 else b) || (a.isNaN() && b.isNaN())
  }

  fun floatEquals(a: Float, b: Float): Boolean {
    return (if (a == 0.0f) 0.0f else a) == (if (b == 0.0f) 0.0f else b) || (a.isNaN() && b.isNaN())
  }

  fun doubleHash(d: Double): Int {
    val normalized = if (d == 0.0) 0.0 else d
    val bits = java.lang.Double.doubleToLongBits(normalized)
    return (bits xor (bits ushr 32)).toInt()
  }

  fun floatHash(f: Float): Int {
    val normalized = if (f == 0.0f) 0.0f else f
    return java.lang.Float.floatToIntBits(normalized)
  }

  fun deepEquals(a: Any?, b: Any?): Boolean {
    if (a === b) {
      return true
    }
    if (a == null || b == null) {
      return false
    }
    if (a is ByteArray && b is ByteArray) {
      return a.contentEquals(b)
    }
    if (a is IntArray && b is IntArray) {
      return a.contentEquals(b)
    }
    if (a is LongArray && b is LongArray) {
      return a.contentEquals(b)
    }
    if (a is DoubleArray && b is DoubleArray) {
      if (a.size != b.size) return false
      for (i in a.indices) {
        if (!doubleEquals(a[i], b[i])) return false
      }
      return true
    }
    if (a is FloatArray && b is FloatArray) {
      if (a.size != b.size) return false
      for (i in a.indices) {
        if (!floatEquals(a[i], b[i])) return false
      }
      return true
    }
    if (a is Array<*> && b is Array<*>) {
      if (a.size != b.size) return false
      for (i in a.indices) {
        if (!deepEquals(a[i], b[i])) return false
      }
      return true
    }
    if (a is List<*> && b is List<*>) {
      if (a.size != b.size) return false
      val iterA = a.iterator()
      val iterB = b.iterator()
      while (iterA.hasNext() && iterB.hasNext()) {
        if (!deepEquals(iterA.next(), iterB.next())) return false
      }
      return true
    }
    if (a is Map<*, *> && b is Map<*, *>) {
      if (a.size != b.size) return false
      for (entry in a) {
        val key = entry.key
        var found = false
        for (bEntry in b) {
          if (deepEquals(key, bEntry.key)) {
            if (deepEquals(entry.value, bEntry.value)) {
              found = true
              break
            } else {
              return false
            }
          }
        }
        if (!found) return false
      }
      return true
    }
    if (a is Double && b is Double) {
      return doubleEquals(a, b)
    }
    if (a is Float && b is Float) {
      return floatEquals(a, b)
    }
    return a == b
  }

  fun deepHash(value: Any?): Int {
    return when (value) {
      null -> 0
      is ByteArray -> value.contentHashCode()
      is IntArray -> value.contentHashCode()
      is LongArray -> value.contentHashCode()
      is DoubleArray -> {
        var result = 1
        for (item in value) {
          result = 31 * result + doubleHash(item)
        }
        result
      }
      is FloatArray -> {
        var result = 1
        for (item in value) {
          result = 31 * result + floatHash(item)
        }
        result
      }
      is Array<*> -> {
        var result = 1
        for (item in value) {
          result = 31 * result + deepHash(item)
        }
        result
      }
      is List<*> -> {
        var result = 1
        for (item in value) {
          result = 31 * result + deepHash(item)
        }
        result
      }
      is Map<*, *> -> {
        var result = 0
        for (entry in value) {
          result += ((deepHash(entry.key) * 31) xor deepHash(entry.value))
        }
        result
      }
      is Double -> doubleHash(value)
      is Float -> floatHash(value)
      else -> value.hashCode()
    }
  }
}

class PermissionsBridgeError (
  val code: String,
  override val message: String? = null,
  val details: Any? = null
) : RuntimeException()

enum class PermissionStatusMessage(val raw: Int) {
  GRANTED(0),
  LIMITED(1),
  PROVISIONAL(2),
  DENIED(3),
  PERMANENTLY_DENIED(4),
  RESTRICTED(5),
  NOT_DETERMINED(6),
  UNAVAILABLE(7);

  companion object {
    private val pigeonValues = values()

    fun ofRaw(raw: Int): PermissionStatusMessage? {
      return pigeonValues.getOrNull(raw)
    }
  }
}

data class PermissionStateMessage (
  val kind: String,
  val status: PermissionStatusMessage,
  val isRationaleNeeded: Boolean,
  val isPrecise: Boolean,
  val isAlways: Boolean,
  val isWriteOnly: Boolean,
  val isSetUp: Boolean
)
 {
  companion object {
    fun fromList(pigeonVar_list: List<Any?>): PermissionStateMessage {
      val kind = pigeonVar_list[0] as String
      val status = pigeonVar_list[1] as PermissionStatusMessage
      val isRationaleNeeded = pigeonVar_list[2] as Boolean
      val isPrecise = pigeonVar_list[3] as Boolean
      val isAlways = pigeonVar_list[4] as Boolean
      val isWriteOnly = pigeonVar_list[5] as Boolean
      val isSetUp = pigeonVar_list[6] as Boolean
      return PermissionStateMessage(kind, status, isRationaleNeeded, isPrecise, isAlways, isWriteOnly, isSetUp)
    }
  }
  fun toList(): List<Any?> {
    return listOf(
      kind,
      status,
      isRationaleNeeded,
      isPrecise,
      isAlways,
      isWriteOnly,
      isSetUp,
    )
  }
  override fun equals(other: Any?): Boolean {
    if (other == null || other.javaClass != javaClass) {
      return false
    }
    if (this === other) {
      return true
    }
    val other = other as PermissionStateMessage
    return PermissionsPigeonUtils.deepEquals(this.kind, other.kind) && PermissionsPigeonUtils.deepEquals(this.status, other.status) && PermissionsPigeonUtils.deepEquals(this.isRationaleNeeded, other.isRationaleNeeded) && PermissionsPigeonUtils.deepEquals(this.isPrecise, other.isPrecise) && PermissionsPigeonUtils.deepEquals(this.isAlways, other.isAlways) && PermissionsPigeonUtils.deepEquals(this.isWriteOnly, other.isWriteOnly) && PermissionsPigeonUtils.deepEquals(this.isSetUp, other.isSetUp)
  }

  override fun hashCode(): Int {
    var result = javaClass.hashCode()
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.kind)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.status)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isRationaleNeeded)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isPrecise)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isAlways)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isWriteOnly)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isSetUp)
    return result
  }
  override fun toString(): String {
    return "PermissionStateMessage(kind=$kind, status=$status, isRationaleNeeded=$isRationaleNeeded, isPrecise=$isPrecise, isAlways=$isAlways, isWriteOnly=$isWriteOnly, isSetUp=$isSetUp)"
  }
}

data class PermissionRequestMessage (
  val kind: String,
  val isPrecise: Boolean,
  val isAlways: Boolean,
  val isWriteOnly: Boolean,
  val isProvisional: Boolean,
  val uses: List<String>
)
 {
  companion object {
    fun fromList(pigeonVar_list: List<Any?>): PermissionRequestMessage {
      val kind = pigeonVar_list[0] as String
      val isPrecise = pigeonVar_list[1] as Boolean
      val isAlways = pigeonVar_list[2] as Boolean
      val isWriteOnly = pigeonVar_list[3] as Boolean
      val isProvisional = pigeonVar_list[4] as Boolean
      val uses = pigeonVar_list[5] as List<String>
      return PermissionRequestMessage(kind, isPrecise, isAlways, isWriteOnly, isProvisional, uses)
    }
  }
  fun toList(): List<Any?> {
    return listOf(
      kind,
      isPrecise,
      isAlways,
      isWriteOnly,
      isProvisional,
      uses,
    )
  }
  override fun equals(other: Any?): Boolean {
    if (other == null || other.javaClass != javaClass) {
      return false
    }
    if (this === other) {
      return true
    }
    val other = other as PermissionRequestMessage
    return PermissionsPigeonUtils.deepEquals(this.kind, other.kind) && PermissionsPigeonUtils.deepEquals(this.isPrecise, other.isPrecise) && PermissionsPigeonUtils.deepEquals(this.isAlways, other.isAlways) && PermissionsPigeonUtils.deepEquals(this.isWriteOnly, other.isWriteOnly) && PermissionsPigeonUtils.deepEquals(this.isProvisional, other.isProvisional) && PermissionsPigeonUtils.deepEquals(this.uses, other.uses)
  }

  override fun hashCode(): Int {
    var result = javaClass.hashCode()
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.kind)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isPrecise)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isAlways)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isWriteOnly)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.isProvisional)
    result = 31 * result + PermissionsPigeonUtils.deepHash(this.uses)
    return result
  }
  override fun toString(): String {
    return "PermissionRequestMessage(kind=$kind, isPrecise=$isPrecise, isAlways=$isAlways, isWriteOnly=$isWriteOnly, isProvisional=$isProvisional, uses=$uses)"
  }
}
private open class PermissionsPigeonCodec : StandardMessageCodec() {
  override fun readValueOfType(type: Byte, buffer: ByteBuffer): Any? {
    return when (type) {
      129.toByte() -> {
        (readValue(buffer) as Long?)?.let {
          PermissionStatusMessage.ofRaw(it.toInt())
        }
      }
      130.toByte() -> {
        (readValue(buffer) as? List<Any?>)?.let {
          PermissionStateMessage.fromList(it)
        }
      }
      131.toByte() -> {
        (readValue(buffer) as? List<Any?>)?.let {
          PermissionRequestMessage.fromList(it)
        }
      }
      else -> super.readValueOfType(type, buffer)
    }
  }
  override fun writeValue(stream: ByteArrayOutputStream, value: Any?)   {
    when (value) {
      is PermissionStatusMessage -> {
        stream.write(129)
        writeValue(stream, value.raw.toLong())
      }
      is PermissionStateMessage -> {
        stream.write(130)
        writeValue(stream, value.toList())
      }
      is PermissionRequestMessage -> {
        stream.write(131)
        writeValue(stream, value.toList())
      }
      else -> super.writeValue(stream, value)
    }
  }
}

interface PermissionsHostApi {
  suspend fun read(kind: String): PermissionStateMessage
  suspend fun request(request: PermissionRequestMessage): PermissionStateMessage
  suspend fun selectMore(kind: String): PermissionStateMessage
  suspend fun openSettings(kind: String?): Boolean
  fun follow(kinds: List<String>)

  companion object {
    val codec: MessageCodec<Any?> by lazy {
      PermissionsPigeonCodec()
    }
    @JvmOverloads
    fun setUp(binaryMessenger: BinaryMessenger, api: PermissionsHostApi?, messageChannelSuffix: String = "") {
      val separatedMessageChannelSuffix = if (messageChannelSuffix.isNotEmpty()) ".$messageChannelSuffix" else ""
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.permissions.PermissionsHostApi.read$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { message, reply ->
            val args = message as List<Any?>
            val kindArg = args[0] as String
            CoroutineScope(Dispatchers.Main).launch {
              val wrapped: List<Any?> = try {
                listOf(api.read(kindArg))
              } catch (exception: Throwable) {
                PermissionsPigeonUtils.wrapError(exception)
              }
              reply.reply(wrapped)
            }
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.permissions.PermissionsHostApi.request$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { message, reply ->
            val args = message as List<Any?>
            val requestArg = args[0] as PermissionRequestMessage
            CoroutineScope(Dispatchers.Main).launch {
              val wrapped: List<Any?> = try {
                listOf(api.request(requestArg))
              } catch (exception: Throwable) {
                PermissionsPigeonUtils.wrapError(exception)
              }
              reply.reply(wrapped)
            }
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.permissions.PermissionsHostApi.selectMore$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { message, reply ->
            val args = message as List<Any?>
            val kindArg = args[0] as String
            CoroutineScope(Dispatchers.Main).launch {
              val wrapped: List<Any?> = try {
                listOf(api.selectMore(kindArg))
              } catch (exception: Throwable) {
                PermissionsPigeonUtils.wrapError(exception)
              }
              reply.reply(wrapped)
            }
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.permissions.PermissionsHostApi.openSettings$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { message, reply ->
            val args = message as List<Any?>
            val kindArg = args[0] as String?
            CoroutineScope(Dispatchers.Main).launch {
              val wrapped: List<Any?> = try {
                listOf(api.openSettings(kindArg))
              } catch (exception: Throwable) {
                PermissionsPigeonUtils.wrapError(exception)
              }
              reply.reply(wrapped)
            }
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.permissions.PermissionsHostApi.follow$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { message, reply ->
            val args = message as List<Any?>
            val kindsArg = args[0] as List<String>
            val wrapped: List<Any?> = try {
              api.follow(kindsArg)
              listOf(null)
            } catch (exception: Throwable) {
              PermissionsPigeonUtils.wrapError(exception)
            }
            reply.reply(wrapped)
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
    }
  }
}
class PermissionsFlutterApi(private val binaryMessenger: BinaryMessenger, private val messageChannelSuffix: String = "") {
  companion object {
    val codec: MessageCodec<Any?> by lazy {
      PermissionsPigeonCodec()
    }
  }
  suspend fun changed(statesArg: List<PermissionStateMessage>)
{
    val separatedMessageChannelSuffix = if (messageChannelSuffix.isNotEmpty()) ".$messageChannelSuffix" else ""
    return suspendCancellableCoroutine { continuation ->
      val channelName = "dev.flutter.pigeon.permissions.PermissionsFlutterApi.changed$separatedMessageChannelSuffix"
      val channel = BasicMessageChannel<Any?>(binaryMessenger, channelName, codec)
      channel.send(listOf(statesArg)) {
        if (it is List<*>) {
          if (it.size > 1) {
            continuation.resumeWithException(PermissionsBridgeError(it[0] as String, it[1] as String, it[2] as String?))
          } else {
            continuation.resume(Unit)
          }
        } else {
          continuation.resumeWithException(PermissionsPigeonUtils.createConnectionError(channelName))
        }
      }
    }
  }
}
