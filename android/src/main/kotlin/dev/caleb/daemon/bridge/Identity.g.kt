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
private object IdentityPigeonUtils {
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

class BridgeError (
  val code: String,
  override val message: String? = null,
  val details: Any? = null
) : RuntimeException()

data class AppMessage (
  val name: String,
  val packageName: String,
  val version: String,
  val buildNumber: String,
  val isSandboxed: Boolean? = null,
  val isElevated: Boolean? = null
)
 {
  companion object {
    fun fromList(pigeonVar_list: List<Any?>): AppMessage {
      val name = pigeonVar_list[0] as String
      val packageName = pigeonVar_list[1] as String
      val version = pigeonVar_list[2] as String
      val buildNumber = pigeonVar_list[3] as String
      val isSandboxed = pigeonVar_list[4] as Boolean?
      val isElevated = pigeonVar_list[5] as Boolean?
      return AppMessage(name, packageName, version, buildNumber, isSandboxed, isElevated)
    }
  }
  fun toList(): List<Any?> {
    return listOf(
      name,
      packageName,
      version,
      buildNumber,
      isSandboxed,
      isElevated,
    )
  }
  override fun equals(other: Any?): Boolean {
    if (other == null || other.javaClass != javaClass) {
      return false
    }
    if (this === other) {
      return true
    }
    val other = other as AppMessage
    return IdentityPigeonUtils.deepEquals(this.name, other.name) && IdentityPigeonUtils.deepEquals(this.packageName, other.packageName) && IdentityPigeonUtils.deepEquals(this.version, other.version) && IdentityPigeonUtils.deepEquals(this.buildNumber, other.buildNumber) && IdentityPigeonUtils.deepEquals(this.isSandboxed, other.isSandboxed) && IdentityPigeonUtils.deepEquals(this.isElevated, other.isElevated)
  }

  override fun hashCode(): Int {
    var result = javaClass.hashCode()
    result = 31 * result + IdentityPigeonUtils.deepHash(this.name)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.packageName)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.version)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.buildNumber)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.isSandboxed)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.isElevated)
    return result
  }
  override fun toString(): String {
    return "AppMessage(name=$name, packageName=$packageName, version=$version, buildNumber=$buildNumber, isSandboxed=$isSandboxed, isElevated=$isElevated)"
  }
}

data class HardwareMessage (
  val manufacturer: String? = null,
  val model: String? = null,
  val osName: String,
  val osVersion: String,
  val hasHaptics: Boolean? = null
)
 {
  companion object {
    fun fromList(pigeonVar_list: List<Any?>): HardwareMessage {
      val manufacturer = pigeonVar_list[0] as String?
      val model = pigeonVar_list[1] as String?
      val osName = pigeonVar_list[2] as String
      val osVersion = pigeonVar_list[3] as String
      val hasHaptics = pigeonVar_list[4] as Boolean?
      return HardwareMessage(manufacturer, model, osName, osVersion, hasHaptics)
    }
  }
  fun toList(): List<Any?> {
    return listOf(
      manufacturer,
      model,
      osName,
      osVersion,
      hasHaptics,
    )
  }
  override fun equals(other: Any?): Boolean {
    if (other == null || other.javaClass != javaClass) {
      return false
    }
    if (this === other) {
      return true
    }
    val other = other as HardwareMessage
    return IdentityPigeonUtils.deepEquals(this.manufacturer, other.manufacturer) && IdentityPigeonUtils.deepEquals(this.model, other.model) && IdentityPigeonUtils.deepEquals(this.osName, other.osName) && IdentityPigeonUtils.deepEquals(this.osVersion, other.osVersion) && IdentityPigeonUtils.deepEquals(this.hasHaptics, other.hasHaptics)
  }

  override fun hashCode(): Int {
    var result = javaClass.hashCode()
    result = 31 * result + IdentityPigeonUtils.deepHash(this.manufacturer)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.model)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.osName)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.osVersion)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.hasHaptics)
    return result
  }
  override fun toString(): String {
    return "HardwareMessage(manufacturer=$manufacturer, model=$model, osName=$osName, osVersion=$osVersion, hasHaptics=$hasHaptics)"
  }
}

data class IdentityMessage (
  val app: AppMessage,
  val hardware: HardwareMessage
)
 {
  companion object {
    fun fromList(pigeonVar_list: List<Any?>): IdentityMessage {
      val app = pigeonVar_list[0] as AppMessage
      val hardware = pigeonVar_list[1] as HardwareMessage
      return IdentityMessage(app, hardware)
    }
  }
  fun toList(): List<Any?> {
    return listOf(
      app,
      hardware,
    )
  }
  override fun equals(other: Any?): Boolean {
    if (other == null || other.javaClass != javaClass) {
      return false
    }
    if (this === other) {
      return true
    }
    val other = other as IdentityMessage
    return IdentityPigeonUtils.deepEquals(this.app, other.app) && IdentityPigeonUtils.deepEquals(this.hardware, other.hardware)
  }

  override fun hashCode(): Int {
    var result = javaClass.hashCode()
    result = 31 * result + IdentityPigeonUtils.deepHash(this.app)
    result = 31 * result + IdentityPigeonUtils.deepHash(this.hardware)
    return result
  }
  override fun toString(): String {
    return "IdentityMessage(app=$app, hardware=$hardware)"
  }
}
private open class IdentityPigeonCodec : StandardMessageCodec() {
  override fun readValueOfType(type: Byte, buffer: ByteBuffer): Any? {
    return when (type) {
      129.toByte() -> {
        (readValue(buffer) as? List<Any?>)?.let {
          AppMessage.fromList(it)
        }
      }
      130.toByte() -> {
        (readValue(buffer) as? List<Any?>)?.let {
          HardwareMessage.fromList(it)
        }
      }
      131.toByte() -> {
        (readValue(buffer) as? List<Any?>)?.let {
          IdentityMessage.fromList(it)
        }
      }
      else -> super.readValueOfType(type, buffer)
    }
  }
  override fun writeValue(stream: ByteArrayOutputStream, value: Any?)   {
    when (value) {
      is AppMessage -> {
        stream.write(129)
        writeValue(stream, value.toList())
      }
      is HardwareMessage -> {
        stream.write(130)
        writeValue(stream, value.toList())
      }
      is IdentityMessage -> {
        stream.write(131)
        writeValue(stream, value.toList())
      }
      else -> super.writeValue(stream, value)
    }
  }
}

interface IdentityHostApi {
  fun read(): IdentityMessage

  companion object {
    val codec: MessageCodec<Any?> by lazy {
      IdentityPigeonCodec()
    }
    @JvmOverloads
    fun setUp(binaryMessenger: BinaryMessenger, api: IdentityHostApi?, messageChannelSuffix: String = "") {
      val separatedMessageChannelSuffix = if (messageChannelSuffix.isNotEmpty()) ".$messageChannelSuffix" else ""
      run {
        val channel = BasicMessageChannel<Any?>(binaryMessenger, "dev.flutter.pigeon.daemon.IdentityHostApi.read$separatedMessageChannelSuffix", codec)
        if (api != null) {
          channel.setMessageHandler { _, reply ->
            val wrapped: List<Any?> = try {
              listOf(api.read())
            } catch (exception: Throwable) {
              IdentityPigeonUtils.wrapError(exception)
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
