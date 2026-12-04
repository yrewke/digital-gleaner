package dev.irewak.engine_spike

import android.os.Handler
import android.os.Looper
import com.yausername.youtubedl_android.YoutubeDL
import com.yausername.youtubedl_android.YoutubeDLException
import com.yausername.youtubedl_android.YoutubeDLRequest
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.Executors

/**
 * Engine spike bridge. Dart sends raw yt-dlp arguments and gets raw text back.
 * The real gleaner_engine keeps the same shape: Kotlin only runs yt-dlp,
 * Dart builds arguments and parses JSON.
 */
class MainActivity : FlutterActivity() {
    private val worker = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "spike/ytdlp")
            .setMethodCallHandler { call, result ->
                worker.execute {
                    try {
                        val value: Any = when (call.method) {
                            "init" -> init()
                            "run" -> run(call.argument<List<String>>("args")!!)
                            "update" -> update(call.argument<String>("channel") ?: "stable")
                            else -> {
                                main.post { result.notImplemented() }
                                return@execute
                            }
                        }
                        main.post { result.success(value) }
                    } catch (e: Throwable) {
                        main.post { result.error(e.javaClass.simpleName, e.message, e.stackTraceToString()) }
                    }
                }
            }
    }

    private fun init(): Map<String, Any?> {
        val t0 = System.currentTimeMillis()
        YoutubeDL.getInstance().init(applicationContext)
        return mapOf(
            "initMs" to System.currentTimeMillis() - t0,
            "updaterVersion" to YoutubeDL.getInstance().version(applicationContext),
            "filesDir" to filesDir.absolutePath,
            "cacheDir" to cacheDir.absolutePath,
            "nativeLibDir" to applicationInfo.nativeLibraryDir,
        )
    }

    /** Runs yt-dlp with [args]. Never throws for a non-zero exit: returns it. */
    private fun run(args: List<String>): Map<String, Any?> {
        val request = YoutubeDLRequest(emptyList<String>()).addCommands(args)
        val t0 = System.currentTimeMillis()
        return try {
            val r = YoutubeDL.getInstance().execute(request, null, false, null)
            mapOf("exitCode" to r.exitCode, "out" to r.out, "err" to r.err,
                "ms" to System.currentTimeMillis() - t0, "command" to r.command.joinToString(" "))
        } catch (e: YoutubeDLException) {
            // The library throws on exit > 0 and puts stderr in the message.
            mapOf("exitCode" to 1, "out" to "", "err" to (e.message ?: ""),
                "ms" to System.currentTimeMillis() - t0)
        }
    }

    private fun update(channel: String): Map<String, Any?> {
        val ch = when (channel) {
            "nightly" -> YoutubeDL.UpdateChannel.NIGHTLY
            else -> YoutubeDL.UpdateChannel.STABLE
        }
        val t0 = System.currentTimeMillis()
        val status = YoutubeDL.getInstance().updateYoutubeDL(applicationContext, ch)
        return mapOf(
            "status" to status?.name,
            "version" to YoutubeDL.getInstance().version(applicationContext),
            "ms" to System.currentTimeMillis() - t0,
        )
    }
}
