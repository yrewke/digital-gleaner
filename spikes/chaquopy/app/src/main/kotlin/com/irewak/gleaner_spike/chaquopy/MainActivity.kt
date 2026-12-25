package com.irewak.gleaner_spike.chaquopy

import android.app.Activity
import android.app.ActivityManager
import android.content.ClipData
import android.content.ClipboardManager
import android.os.Build
import android.os.Bundle
import android.os.SystemClock
import android.text.InputType
import android.util.Log
import android.view.WindowManager
import android.widget.Button
import android.widget.EditText
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform
import java.io.File
import kotlin.concurrent.thread

private const val YOUTUBE = "https://www.youtube.com/watch?v=aircAruvnKk"
private const val TIKTOK = "https://www.tiktok.com/@nasa/video/7707774305056083213"
private const val DONE = "ALL STEPS DONE"

class MainActivity : Activity() {
    private lateinit var youtube: EditText
    private lateinit var tiktok: EditText
    private lateinit var run: Button
    private lateinit var output: TextView

    // Saved after every change: a native crash in one step must not lose the report.
    private val file by lazy { File(filesDir, "report.txt") }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        youtube = urlField(YOUTUBE)
        tiktok = urlField(TIKTOK)
        run = Button(this).apply { text = "Run all"; setOnClickListener { runAll() } }
        val copy = Button(this).apply { text = "Copy report"; setOnClickListener { copyReport() } }
        output = TextView(this).apply {
            typeface = android.graphics.Typeface.MONOSPACE
            textSize = 11f
            setTextIsSelectable(true)
        }
        val column = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setPadding(24, 24, 24, 24)
            for (view in listOf(label("YouTube URL"), youtube, label("TikTok URL"), tiktok, run, copy, output)) addView(view)
        }
        setContentView(ScrollView(this).apply { fitsSystemWindows = true; addView(column) })
        output.text = previousReport()
        if (intent.getBooleanExtra("autorun", false)) runAll() // used by the CI emulator
    }

    private fun label(value: String) = TextView(this).apply { text = value }

    private fun urlField(value: String) = EditText(this).apply {
        setText(value)
        inputType = InputType.TYPE_CLASS_TEXT or InputType.TYPE_TEXT_VARIATION_URI
    }

    private fun previousReport(): String {
        if (!file.exists()) return "Press Run all. It takes about a minute.\n"
        val text = file.readText()
        if (DONE in text) return text
        var note = "\nTHE APP PROCESS ENDED BEFORE THIS RUN FINISHED (see the last line above)\n"
        if (Build.VERSION.SDK_INT >= 30) {
            getSystemService(ActivityManager::class.java)
                .getHistoricalProcessExitReasons(packageName, 0, 1)
                .firstOrNull()?.let { note += "exit info: $it\n" }
        }
        file.appendText(note)
        return text + note
    }

    private fun append(text: String) {
        file.appendText(text)
        runOnUiThread { output.append(text) }
    }

    private fun runAll() {
        run.isEnabled = false
        window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
        val urls = arrayOf(youtube.text.toString(), tiktok.text.toString())
        output.text = ""
        file.writeText("")
        thread {
            try {
                runSteps(urls)
            } catch (e: Throwable) {
                append("FAIL outside the steps\n${e.stackTraceToString()}\n")
            }
            append("$DONE\n")
            runOnUiThread {
                run.isEnabled = true
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
            }
        }
    }

    private fun runSteps(urls: Array<String>) {
        val version = packageManager.getPackageInfo(packageName, 0).versionName
        append(
            "Gleaner Chaquopy spike $version\n" +
                "${Build.MANUFACTURER} ${Build.MODEL}, Android ${Build.VERSION.RELEASE} (API ${Build.VERSION.SDK_INT}), " +
                "${Build.SUPPORTED_ABIS.joinToString()}\nYouTube: ${urls[0]}\nTikTok: ${urls[1]}\n\n"
        )
        val cold = !Python.isStarted()
        val start = SystemClock.elapsedRealtime()
        if (cold) Python.start(AndroidPlatform(applicationContext))
        append("Python.start: ${SystemClock.elapsedRealtime() - start} ms${if (cold) "" else " (already running)"}\n\n")
        val spike = Python.getInstance().getModule("spike")
        for (index in 0 until spike.callAttr("count").toInt()) {
            append("running ${spike.callAttr("title", index)} ...\n")
            try {
                append(spike.callAttr("run_step", index, urls[0], urls[1]).toString() + "\n")
            } catch (e: Throwable) {
                append("[FAIL] step ${index + 1}\n${e.stackTraceToString()}\n")
            }
        }
    }

    private fun copyReport() {
        val report = output.text.toString()
        val clipboard = getSystemService(ClipboardManager::class.java)
        clipboard.setPrimaryClip(ClipData.newPlainText("Gleaner Chaquopy spike report", report))
        // Read it back: the toast must not claim a copy that Android cut short.
        val copied = clipboard.primaryClip?.getItemAt(0)?.text?.toString()
        val message = if (copied == report) "Report copied (${report.length} characters)" else "COPY FAILED: use text selection"
        Log.i("spike", message)
        Toast.makeText(this, message, Toast.LENGTH_SHORT).show()
    }
}
