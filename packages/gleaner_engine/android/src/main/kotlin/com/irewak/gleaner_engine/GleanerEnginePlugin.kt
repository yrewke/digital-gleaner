package com.irewak.gleaner_engine

import android.content.Context
import android.os.Handler
import android.os.Looper
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLException
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.util.concurrent.Executors

/**
 * Runs yt-dlp through youtubedl-android. Nothing else: Dart builds every
 * argument, parses every output and owns the updater. Keep it that way, so a
 * yt-dlp change never needs Kotlin changes.
 *
 * Methods: init, run(id, args), kill(id), activate(path).
 * Events on gleaner_engine/lines: {id, line} for each stdout line of a run.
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
                    "init" -> init()
                    "run" -> run(call.argument<String>("id")!!, call.argument<List<String>>("args")!!)
                    "kill" -> YoutubeDL.getInstance().destroyProcessById(call.argument<String>("id")!!)
                    "activate" -> activate(call.argument<String>("path"))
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

    private fun init(): Map<String, Any> {
        YoutubeDL.getInstance().init(context) // no-op after the first call
        return mapOf("filesDir" to context.filesDir.absolutePath, "cacheDir" to context.cacheDir.absolutePath)
    }

    /** Never throws for a yt-dlp failure: returns its exit code and stderr. */
    private fun run(id: String, args: List<String>): Map<String, Any> {
        YoutubeDL.getInstance().init(context)
        val request = YoutubeDLRequest(emptyList<String>()).addCommands(args)
        return try {
            val r = YoutubeDL.getInstance().execute(request, id, false) { _, _, line ->
                main.post { sink?.success(mapOf("id" to id, "line" to line)) }
            }
            mapOf("exitCode" to r.exitCode, "out" to r.out, "err" to r.err)
        } catch (e: YoutubeDL.CanceledException) {
            mapOf("exitCode" to 130, "out" to "", "err" to "cancelled")
        } catch (e: YoutubeDLException) {
            // The library throws on exit > 0 with stderr as the message.
            mapOf("exitCode" to 1, "out" to "", "err" to (e.message ?: ""))
        }
    }

    /** The library always runs this file. Null path restores the bundled yt-dlp. */
    private fun activate(path: String?) {
        val dir = File(context.noBackupFilesDir, "${YoutubeDL.baseName}/${YoutubeDL.ytdlpDirName}")
        val target = File(dir, YoutubeDL.ytdlpBin)
        if (path == null) {
            dir.deleteRecursively()
            YoutubeDL.getInstance().init_ytdlp(context, dir)
            return
        }
        dir.mkdirs()
        val tmp = File(dir, "${YoutubeDL.ytdlpBin}.tmp")
        File(path).copyTo(tmp, overwrite = true)
        if (!tmp.renameTo(target)) {
            target.delete()
            check(tmp.renameTo(target)) { "could not activate $path" }
        }
    }
}
