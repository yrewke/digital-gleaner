package com.irewak.gleaner_engine

import android.app.Service
import android.content.Intent
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Message
import android.os.Messenger
import android.os.ParcelFileDescriptor
import android.os.Process
import com.chaquo.python.Python
import com.chaquo.python.android.AndroidPlatform

/**
 * Hosts one Python interpreter in an Android process of its own, so a run can
 * be stopped the way a desktop run is: by killing the process. A blocked
 * network read inside Python cannot be interrupted any other way.
 *
 * One run at a time. Output goes to the pipes that come with the request.
 */
open class PythonService : Service() {
    private val worker = HandlerThread("python").apply { start() }
    private val messenger by lazy { Messenger(Handler(worker.looper, ::handle)) }

    override fun onBind(intent: Intent): IBinder = messenger.binder

    private fun handle(msg: Message): Boolean {
        val reply = msg.replyTo ?: return true
        if (msg.what == HELLO) {
            reply.send(Message.obtain(null, HELLO, Process.myPid(), 0))
            return true
        }
        val data = msg.data.apply { classLoader = PythonService::class.java.classLoader }
        @Suppress("DEPRECATION")
        val fds = listOf("out", "err").map { data.getParcelable<ParcelFileDescriptor>(it)!! }
        val code = try {
            if (!Python.isStarted()) Python.start(AndroidPlatform(applicationContext))
            val host = Python.getInstance().getModule("gleaner_host")
            // From here on Python owns and closes the two descriptors.
            val (out, err) = fds.map { it.detachFd() }
            host.callAttr("run", data.getString("module"), data.getStringArray("args"), data.getStringArray("libs"), out, err).toInt()
        } catch (e: Throwable) {
            try {
                ParcelFileDescriptor.AutoCloseOutputStream(fds[1]).use { it.write(e.stackTraceToString().toByteArray()) }
                fds[0].close()
            } catch (_: Exception) {
                // Python already took them.
            }
            START_FAILED
        }
        reply.send(Message.obtain(null, RUN, code, 0))
        return true
    }

    companion object {
        const val HELLO = 1
        const val RUN = 2
        const val START_FAILED = 127
    }
}

/** Two processes, so a link check can run beside a reap and be killed alone. */
class PythonServiceA : PythonService()

class PythonServiceB : PythonService()
