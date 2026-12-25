package com.irewak.gleaner_engine

import android.content.Context
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Runs Python modules through Chaquopy. Nothing else: Dart builds every
 * argument, parses every output and owns the updater. Keep it that way, so a
 * yt-dlp change never needs Kotlin changes.
 *
 * Methods: init, run(id, module, args, libs), kill(id).
 * Events on gleaner_engine/lines: {id, line} for each output line of a run.
 */
class GleanerEnginePlugin : FlutterPlugin, MethodChannel.MethodCallHandler, EventChannel.StreamHandler {
    private lateinit var context: Context
    private lateinit var methods: MethodChannel
    private lateinit var events: EventChannel
    private var sink: EventChannel.EventSink? = null
    private val pool = Executors.newCachedThreadPool()
    private val main = Handler(Looper.getMainLooper())

    override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        context = binding.applicationContext
        methods = MethodChannel(binding.binaryMessenger, "gleaner_engine").also { it.setMethodCallHandler(this) }
        events = EventChannel(binding.binaryMessenger, "gleaner_engine/lines").also { it.setStreamHandler(this) }
    }

    override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
        methods.setMethodCallHandler(null)
        events.setStreamHandler(null)
    }

    override fun onListen(arguments: Any?, events: EventChannel.EventSink) {
        sink = events
    }

    override fun onCancel(arguments: Any?) {
        sink = null
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        pool.execute {
            try {
                val value: Any? = when (call.method) {
                    "init" -> mapOf(
                        "filesDir" to context.filesDir.absolutePath,
                        "cacheDir" to context.cacheDir.absolutePath,
                        "nativeLibraryDir" to context.applicationInfo.nativeLibraryDir,
                    )
                    "run" -> run(call)
                    "kill" -> runs(context).kill(call.argument<String>("id")!!)
                    else -> {
                        main.post { result.notImplemented() }
                        return@execute
                    }
                }
                main.post { result.success(if (value is Unit) null else value) }
            } catch (e: Throwable) {
                val code = if (call.method == "run" || call.method == "init") "start" else "error"
                main.post { result.error(code, e.message, e.stackTraceToString()) }
            }
        }
    }

    /** Never throws for a failed run: returns its exit code and stderr. */
    private fun run(call: MethodCall): Map<String, Any> {
        val id = call.argument<String>("id")!!
        val outcome = runs(context).run(
            id,
            call.argument<String>("module")!!,
            call.argument<List<String>>("args")!!,
            call.argument<List<String>>("libs")!!,
        ) { line -> main.post { sink?.success(mapOf("id" to id, "line" to line)) } }
        return mapOf("exitCode" to outcome.exitCode, "out" to outcome.out, "err" to outcome.err)
    }

    private companion object {
        // One pair of Python processes for the app, even with several Flutter engines.
        private var shared: PythonRuns? = null

        @Synchronized
        fun runs(context: Context) = shared ?: PythonRuns(context).also { shared = it }
    }
}
