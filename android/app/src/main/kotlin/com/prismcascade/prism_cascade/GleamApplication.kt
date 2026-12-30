package com.prismcascade.prism_cascade

import android.app.ActivityManager
import android.app.Application
import android.content.Context
import android.content.Intent
import android.os.Build
import android.os.Process
import android.util.Log
import java.io.PrintWriter
import java.io.StringWriter
import kotlin.system.exitProcess

class GleamApplication : Application() {
    companion object {
        const val PREFS_NAME = "gleam_crash_shield"
        const val KEY_BOOT_FAILURES = "consecutive_boot_failures"
        const val KEY_LAST_BOOT_MS = "last_boot_ms"
        const val KEY_SAFE_MODE = "safe_mode_active"
        const val KEY_LAST_CRASH = "last_crash_trace"
        const val KEY_LAST_CRASH_TIME = "last_crash_time_ms"
        const val EXTRA_CRASH_TRACE = "extra_crash_trace"
        const val EXTRA_SAFE_MODE_ACTION = "extra_safe_mode_action"

        @Volatile
        private var isHandlingCrash = false
    }

    override fun attachBaseContext(base: Context) {
        super.attachBaseContext(base)
        if (isCrashReportProcess(base)) {
            return
        }

        try {
            val prefs = base.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val now = System.currentTimeMillis()
            val prevFailures = prefs.getInt(KEY_BOOT_FAILURES, 0)
            val lastBoot = prefs.getLong(KEY_LAST_BOOT_MS, 0L)
            val rapidFail = (now - lastBoot) < 20_000L
            val nextFailures = if (rapidFail) prevFailures + 1 else 1
            val enableAutoSafeMode =
                prefs.getBoolean(KEY_SAFE_MODE, false) || nextFailures >= 2

            prefs.edit()
                .putInt(KEY_BOOT_FAILURES, nextFailures)
                .putLong(KEY_LAST_BOOT_MS, now)
                .putBoolean(KEY_SAFE_MODE, enableAutoSafeMode)
                .commit()
        } catch (_: Throwable) {
            // Never let diagnostics setup crash startup.
        }

        installCrashShield()
    }

    private fun isCrashReportProcess(ctx: Context): Boolean {
        return try {
            val processName = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.P) {
                getProcessName()
            } else {
                val pid = Process.myPid()
                val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as? ActivityManager
                am?.runningAppProcesses?.firstOrNull { it.pid == pid }?.processName ?: ""
            }
            processName.endsWith(":crash_report")
        } catch (_: Throwable) {
            false
        }
    }

    private fun installCrashShield() {
        val previousHandler = Thread.getDefaultUncaughtExceptionHandler()
        Thread.setDefaultUncaughtExceptionHandler { thread, throwable ->
            if (isHandlingCrash) {
                previousHandler?.uncaughtException(thread, throwable)
                return@setDefaultUncaughtExceptionHandler
            }
            isHandlingCrash = true
            try {
                val trace = buildDiagnosticTrace(thread, throwable)
                Log.e("GleamCrashShield", trace)

                val prefs = getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
                prefs.edit()
                    .putString(KEY_LAST_CRASH, trace)
                    .putLong(KEY_LAST_CRASH_TIME, System.currentTimeMillis())
                    .putBoolean(KEY_SAFE_MODE, true)
                    .commit()

                val intent = Intent(this, CrashReportActivity::class.java).apply {
                    addFlags(
                        Intent.FLAG_ACTIVITY_NEW_TASK or
                            Intent.FLAG_ACTIVITY_CLEAR_TASK or
                            Intent.FLAG_ACTIVITY_NO_ANIMATION,
                    )
                    putExtra(EXTRA_CRASH_TRACE, trace)
                }
                startActivity(intent)
            } catch (_: Throwable) {
                previousHandler?.uncaughtException(thread, throwable)
            } finally {
                Process.killProcess(Process.myPid())
                exitProcess(10)
            }
        }
    }

    private fun buildDiagnosticTrace(thread: Thread, throwable: Throwable): String {
        val sw = StringWriter()
        val pw = PrintWriter(sw)
        pw.println("Gleam Diagnostics")
        pw.println("Device: ${Build.MANUFACTURER} ${Build.MODEL} (${Build.DEVICE})")
        pw.println("Android: ${Build.VERSION.RELEASE} (SDK ${Build.VERSION.SDK_INT})")
        pw.println("ABIs: ${Build.SUPPORTED_ABIS.joinToString(", ")}")
        pw.println("Thread: ${thread.name}")
        pw.println("---")
        throwable.printStackTrace(pw)
        pw.flush()
        return sw.toString().take(8000)
    }
}
