package com.irewak.gleaner_engine

import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.ServiceConnection
import android.os.Bundle
import android.os.Handler
import android.os.HandlerThread
import android.os.IBinder
import android.os.Message
import android.os.Messenger
import android.os.ParcelFileDescriptor
import android.os.Process
import java.io.File
import java.io.IOException
import java.util.concurrent.CompletableFuture
import java.util.concurrent.TimeUnit
import java.util.concurrent.TimeoutException
import kotlin.concurrent.thread

internal class Outcome(val exitCode: Int, val out: String, val err: String)

/** Starts, streams and kills Python runs. Calls block: use a worker thread. */
internal class PythonRuns(context: Context) {
    private class Run {
        @Volatile var cancelled = false
        var slot: Slot? = null
    }

    private val lock = Object()
    private val free = ArrayDeque(
        listOf(Slot(context, PythonServiceA::class.java), Slot(context, PythonServiceB::class.java)),
    )
    private val active = HashMap<String, Run>()

    fun run(id: String, module: String, args: List<String>, libs: List<String>, onLine: (String) -> Unit): Outcome {
        val run = Run()
        val slot = synchronized(lock) {
            active[id] = run
            while (free.isEmpty() && !run.cancelled) lock.wait()
            if (run.cancelled) {
                active.remove(id)
                return CANCELLED
            }
            // A process that already holds this code is warm: no import cost.
            val warm = free.firstOrNull { it.holds(libs) } ?: free.first()
            free.remove(warm)
            warm.also { run.slot = it }
        }
        try {
            return slot.run(module, args, libs, onLine) { run.cancelled }
        } finally {
            synchronized(lock) {
                active.remove(id)
                free.addFirst(slot)
                lock.notifyAll()
            }
        }
    }

    /** Returns when the run's process is gone. */
    fun kill(id: String) {
        val slot = synchronized(lock) {
            val run = active[id] ?: return
            run.cancelled = true
            lock.notifyAll()
            run.slot
        }
        slot?.kill()
    }

    private companion object {
        val CANCELLED = Outcome(Slot.KILLED, "", "cancelled")
    }
}

private class Slot(private val context: Context, private val service: Class<out PythonService>) {
    private class Link(val connection: ServiceConnection, val remote: Messenger, val pid: Int, val libs: List<String>)

    @Volatile private var link: Link? = null

    fun holds(libs: List<String>): Boolean = link?.let { it.libs == libs && it.remote.binder.isBinderAlive } ?: false

    fun run(module: String, args: List<String>, libs: List<String>, onLine: (String) -> Unit, cancelled: () -> Boolean): Outcome {
        // An interpreter keeps the code it imported, so other code needs a new process.
        if (!holds(libs)) {
            kill()
            link = connect(libs)
        }
        if (cancelled()) {
            kill()
            return Outcome(KILLED, "", "cancelled")
        }
        val live = link ?: return Outcome(KILLED, "", "cancelled")

        val exit = CompletableFuture<Int>()
        val (outRead, outWrite) = ParcelFileDescriptor.createPipe()
        val (errRead, errWrite) = ParcelFileDescriptor.createPipe()
        val message = Message.obtain(null, PythonService.RUN).apply {
            data = Bundle().apply {
                putString("module", module)
                putStringArray("args", args.toTypedArray())
                putStringArray("libs", libs.toTypedArray())
                putParcelable("out", outWrite)
                putParcelable("err", errWrite)
            }
            replyTo = replies { if (it.what == PythonService.RUN) exit.complete(it.arg1) }
        }
        try {
            live.remote.send(message)
        } catch (e: android.os.RemoteException) {
            listOf(outRead, errRead).forEach { it.close() }
            return if (cancelled()) Outcome(KILLED, "", "cancelled") else throw IOException("engine process is gone", e)
        } finally {
            // Only the service may hold the write ends: its death then ends both reads.
            outWrite.close()
            errWrite.close()
        }
        val err = StringBuffer()
        val errReader = thread { drain(errRead, err, onLine) }
        val out = StringBuffer()
        drain(outRead, out, onLine)
        errReader.join()
        if (link !== live) return Outcome(KILLED, out.toString(), err.toString())
        val code = try {
            exit.get(1, TimeUnit.SECONDS)
        } catch (e: TimeoutException) {
            KILLED // the process died before it could answer
        }
        return Outcome(code, out.toString(), err.toString())
    }

    fun kill() {
        val old = link ?: return
        link = null
        // Unbind first, or Android starts the service again after the kill.
        try {
            context.unbindService(old.connection)
        } catch (_: IllegalArgumentException) {
            // Another kill was faster.
        }
        for (pid in descendants(old.pid) + old.pid) Process.killProcess(pid)
        val deadline = System.nanoTime() + TimeUnit.SECONDS.toNanos(2)
        while (File("/proc/${old.pid}").exists() && System.nanoTime() < deadline) Thread.sleep(5)
    }

    private fun connect(libs: List<String>): Link {
        val binder = CompletableFuture<IBinder>()
        val connection = object : ServiceConnection {
            override fun onServiceConnected(name: ComponentName, service: IBinder) {
                binder.complete(service)
            }

            override fun onServiceDisconnected(name: ComponentName) = Unit
        }
        try {
            check(context.bindService(Intent(context, service), connection, Context.BIND_AUTO_CREATE)) { "bind refused" }
            val remote = Messenger(binder.get(START_SECONDS, TimeUnit.SECONDS))
            val pid = CompletableFuture<Int>()
            remote.send(Message.obtain(null, PythonService.HELLO).apply { replyTo = replies { pid.complete(it.arg1) } })
            return Link(connection, remote, pid.get(START_SECONDS, TimeUnit.SECONDS), libs)
        } catch (e: Exception) {
            context.unbindService(connection)
            throw IOException("engine process did not start: $e", e)
        }
    }

    private fun drain(fd: ParcelFileDescriptor, keep: StringBuffer, onLine: (String) -> Unit) {
        try {
            ParcelFileDescriptor.AutoCloseInputStream(fd).bufferedReader().forEachLine {
                keep.append(it).append('\n')
                onLine(it)
            }
        } catch (_: IOException) {
            // The process was killed in the middle of a line.
        }
    }

    companion object {
        const val KILLED = 137
        private const val START_SECONDS = 30L
        private val replyThread by lazy { HandlerThread("python-replies").apply { start() } }

        fun replies(onReply: (Message) -> Unit) = Messenger(Handler(replyThread.looper) { onReply(it); true })

        /** Child processes (QuickJS): a killed parent does not take them along. */
        fun descendants(root: Int): List<Int> {
            val parents = HashMap<Int, Int>()
            for (dir in File("/proc").listFiles().orEmpty()) {
                val pid = dir.name.toIntOrNull() ?: continue
                try {
                    // "pid (name) state ppid ...": the name may contain spaces.
                    parents[pid] = File(dir, "stat").readText().substringAfterLast(')').trim().split(' ')[1].toInt()
                } catch (_: Exception) {
                    // Gone, or not ours.
                }
            }
            val found = ArrayList<Int>()
            var level = listOf(root)
            while (level.isNotEmpty()) {
                level = parents.filter { it.value in level }.keys.toList()
                found += level
            }
            return found
        }
    }
}
