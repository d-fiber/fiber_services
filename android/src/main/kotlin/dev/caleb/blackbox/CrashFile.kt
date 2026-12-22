package dev.caleb.blackbox

import org.json.JSONObject
import java.io.File
import java.io.FileOutputStream
import java.io.PrintWriter
import java.io.StringWriter
import kotlin.system.exitProcess

object CrashFile {
    private const val MAX_MESSAGE = 1000
    private const val MAX_STACK = 32000

    @Volatile
    private var file: File? = null

    @Volatile
    private var context: String = "{}"

    @Volatile
    private var isInstalled = false

    @Synchronized
    fun install(folder: File) {
        val target = File(folder, "fiber_blackbox/pending.log")
        target.parentFile?.mkdirs()
        file = target
        if (isInstalled) return
        isInstalled = true
        val previous = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, error ->
            write(error)
            if (previous != null) {
                previous.uncaughtException(thread, error)
            } else {
                android.os.Process.killProcess(android.os.Process.myPid())
                exitProcess(10)
            }
        }
    }

    fun keepContext(json: String) {
        context = json
    }

    @Synchronized
    fun takePending(): String? {
        val target = file ?: return null
        if (!target.exists()) return null
        val text = target.readText()
        target.delete()
        return text.ifBlank { null }
    }

    fun write(error: Throwable) {
        val target = file ?: return
        try {
            val stack = StringWriter().also { error.printStackTrace(PrintWriter(it)) }.toString()
            val line = JSONObject()
                .put("kind", "nativeException")
                .put("type", error.javaClass.name)
                .put("message", (error.message ?: "").take(MAX_MESSAGE))
                .put("stack", stack.take(MAX_STACK))
                .put("time", System.currentTimeMillis())
                .put("platform", "android")
                .put("context", JSONObject(context))
                .toString()
            FileOutputStream(target, true).use { it.write("$line\n".toByteArray()) }
        } catch (_: Throwable) {
        }
    }
}
