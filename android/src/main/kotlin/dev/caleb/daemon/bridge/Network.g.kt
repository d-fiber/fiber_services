@file:Suppress("UNCHECKED_CAST", "ArrayInDataClass")

package dev.caleb.daemon.bridge

import android.util.Log
import io.flutter.plugin.common.BasicMessageChannel
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MessageCodec
import io.flutter.plugin.common.StandardMethodCodec
import io.flutter.plugin.common.StandardMessageCodec
import java.io.ByteArrayOutputStream
import java.nio.ByteBuffer
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException
private object NetworkPigeonUtils {
  fun createConnectionError(channelName: String): BridgeError {
    return BridgeError("channel-error",  "Unable to establish connection on channel: '$channelName'.", "")  }

  fun wrapResult(result: Any?): List<Any?> {
    return listOf(result)
  }

  fun wrapError(exception: Throwable): List<Any?> {
    return if (exception is BridgeError) {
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

enum class NetworkKindMessage(val raw: Int) {
  NONE(0),
  WIFI(1),
  CELLULAR(2),
  ETHERNET(3),
  OTHER(4);

  companion object {
    private val pigeonValues = values()

    fun ofRaw(raw: Int): NetworkKindMessage? {
      return pigeonValues.getOrNull(raw)
    }
  }
}

enum class NetworkReachabilityMessage(val raw: Int) {
  OFFLINE(0),
  WAITING(1),
  CAPTIVE(2),
  DEGRADED(3),
  ONLINE(4);

  companion object {
    private val pigeonValues = values()

    fun ofRaw(raw: Int): NetworkReachabilityMessage? {
      return pigeonValues.getOrNull(raw)
    }
  }
}

data class NetworkMessage (
  val kind: NetworkKindMessage? = null,
  val reachability: NetworkReachabilityMessage,
  val transports: Long,
  val isMetered: Boolean,
  val isConstrained: Boolean,
  val linkDownstreamKbps: Long? = null
)
 {
  companion object {
    fun fromList(pigeonVar_list: List<Any?>): NetworkMessage {
      val kind = pigeonVar_list[0] as NetworkKindMessage?
      val reachability = pigeonVar_list[1] as NetworkReachabilityMessage
      val transports = pigeonVar_list[2] as Long
      val isMetered = pigeonVar_list[3] as Boolean
      val isConstrained = pigeonVar_list[4] as Boolean
      val linkDownstreamKbps = pigeonVar_list[5] as Long?
      return NetworkMessage(kind, reachability, transports, isMetered, isConstrained, linkDownstreamKbps)
    }
  }
  fun toList(): List<Any?> {
    return listOf(
      kind,
      reachability,
      transports,
      isMetered,
      isConstrained,
      linkDownstreamKbps,
    )
  }
  override fun equals(other: Any?): Boolean {
    if (other == null || other.javaClass != javaClass) {
      return false
    }
    if (this === other) {
      return true
    }
    val other = other as NetworkMessage
    return NetworkPigeonUtils.deepEquals(this.kind, other.kind) && NetworkPigeonUtils.deepEquals(this.reachability, other.reachability) && NetworkPigeonUtils.deepEquals(this.transports, other.transports) && NetworkPigeonUtils.deepEquals(this.isMetered, other.isMetered) && NetworkPigeonUtils.deepEquals(this.isConstrained, other.isConstrained) && NetworkPigeonUtils.deepEquals(this.linkDownstreamKbps, other.linkDownstreamKbps)
  }

  override fun hashCode(): Int {
    var result = javaClass.hashCode()
    result = 31 * result + NetworkPigeonUtils.deepHash(this.kind)
    result = 31 * result + NetworkPigeonUtils.deepHash(this.reachability)
    result = 31 * result + NetworkPigeonUtils.deepHash(this.transports)
    result = 31 * result + NetworkPigeonUtils.deepHash(this.isMetered)
    result = 31 * result + NetworkPigeonUtils.deepHash(this.isConstrained)
    result = 31 * result + NetworkPigeonUtils.deepHash(this.linkDownstreamKbps)
    return result
  }
  override fun toString(): String {
    return "NetworkMessage(kind=$kind, reachability=$reachability, transports=$transports, isMetered=$isMetered, isConstrained=$isConstrained, linkDownstreamKbps=$linkDownstreamKbps)"
  }
}
private open class NetworkPigeonCodec : StandardMessageCodec() {
  override fun readValueOfType(type: Byte, buffer: ByteBuffer): Any? {
    return when (type) {
      129.toByte() -> {
        (readValue(buffer) as Long?)?.let {
          NetworkKindMessage.ofRaw(it.toInt())
        }
      }
      130.toByte() -> {
        (readValue(buffer) as Long?)?.let {
          NetworkReachabilityMessage.ofRaw(it.toInt())
        }
      }
      131.toByte() -> {
        (readValue(buffer) as? List<Any?>)?.let {
          NetworkMessage.fromList(it)
        }
      }
      else -> super.readValueOfType(type, buffer)
    }
  }
  override fun writeValue(stream: ByteArrayOutputStream, value: Any?)   {
    when (value) {
      is NetworkKindMessage -> {
        stream.write(129)
        writeValue(stream, value.raw.toLong())
      }
      is NetworkReachabilityMessage -> {
        stream.write(130)
        writeValue(stream, value.raw.toLong())
      }
      is NetworkMessage -> {
        stream.write(131)
        writeValue(stream, value.toList())
      }
      else -> super.writeValue(stream, value)
    }
  }
}

interface NetworkHostApi {
  fun read(): NetworkMessage
  fun listen(isListening: Boolean): NetworkMessage?
  fun setProbeUrl(url: String?)
  suspend fun revalidate(): NetworkMessage
  fun confirm()

  companion object {
    val codec: MessageCodec<Any?> by lazy {
      NetworkPigeonCodec()
    }
    @JvmOverloads
    fun setUp(binaryMessenger: BinaryMessenger, api: NetworkHostApi?, messageChannelSuffix: String = "") {
      val separatedMessageChannelSuffix = if (messageChannelSuffix.isNotEmpty()) ".$messageChannelSuffix" else ""
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.daemon.NetworkHostApi.read$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { _, reply ->
            val wrapped: List<Any?> = try {
              listOf(api.read())
            } catch (exception: Throwable) {
              NetworkPigeonUtils.wrapError(exception)
            }
            reply.reply(wrapped)
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.daemon.NetworkHostApi.listen$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { message, reply ->
            val args = message as List<Any?>
            val isListeningArg = args[0] as Boolean
            val wrapped: List<Any?> = try {
              listOf(api.listen(isListeningArg))
            } catch (exception: Throwable) {
              NetworkPigeonUtils.wrapError(exception)
            }
            reply.reply(wrapped)
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.daemon.NetworkHostApi.setProbeUrl$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { message, reply ->
            val args = message as List<Any?>
            val urlArg = args[0] as String?
            val wrapped: List<Any?> = try {
              api.setProbeUrl(urlArg)
              listOf(null)
            } catch (exception: Throwable) {
              NetworkPigeonUtils.wrapError(exception)
            }
            reply.reply(wrapped)
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.daemon.NetworkHostApi.revalidate$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { _, reply ->
            CoroutineScope(Dispatchers.Main).launch {
              val wrapped: List<Any?> = try {
                listOf(api.revalidate())
              } catch (exception: Throwable) {
                NetworkPigeonUtils.wrapError(exception)
              }
              reply.reply(wrapped)
            }
          }
        } else {
          channel.setMessageHandler(null)
        }
      }
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.daemon.NetworkHostApi.confirm$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { _, reply ->
            val wrapped: List<Any?> = try {
              api.confirm()
              listOf(null)
            } catch (exception: Throwable) {
              NetworkPigeonUtils.wrapError(exception)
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
class NetworkFlutterApi(private val binaryMessenger: BinaryMessenger, private val messageChannelSuffix: String = "") {
  companion object {
    val codec: MessageCodec<Any?> by lazy {
      NetworkPigeonCodec()
    }
  }
  suspend fun changed(valueArg: NetworkMessage)
{
    val separatedMessageChannelSuffix = if (messageChannelSuffix.isNotEmpty()) ".$messageChannelSuffix" else ""
    return suspendCancellableCoroutine { continuation ->
      val channelName = "dev.flutter.pigeon.daemon.NetworkFlutterApi.changed$separatedMessageChannelSuffix"
      val channel = BasicMessageChannel<Any?>(binaryMessenger, channelName, codec)
      channel.send(listOf(valueArg)) {
        if (it is List<*>) {
          if (it.size > 1) {
            continuation.resumeWithException(BridgeError(it[0] as String, it[1] as String, it[2] as String?))
          } else {
            continuation.resume(Unit)
          }
        } else {
          continuation.resumeWithException(NetworkPigeonUtils.createConnectionError(channelName))
        }
      }
    }
  }
}
