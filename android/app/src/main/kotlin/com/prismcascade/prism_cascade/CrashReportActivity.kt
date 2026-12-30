package com.prismcascade.prism_cascade

import android.app.Activity
import android.content.ClipData
import android.content.ClipboardManager
import android.content.Context
import android.content.Intent
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.view.ViewGroup
import android.widget.Button
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView
import android.widget.Toast

class CrashReportActivity : Activity() {
    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        val trace = intent?.getStringExtra(GleamApplication.EXTRA_CRASH_TRACE)
            ?.takeIf { it.isNotBlank() }
            ?: "No crash trace captured."

        val root = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            setBackgroundColor(Color.parseColor("#0D1224"))
            val padH = dp(20)
            val padTop = dp(44)
            val padBottom = dp(28)
            setPadding(padH, padTop, padH, padBottom)
        }

        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.KITKAT_WATCH) {
            root.setOnApplyWindowInsetsListener { view, insets ->
                @Suppress("DEPRECATION")
                val top = insets.systemWindowInsetTop + dp(16)
                @Suppress("DEPRECATION")
                val bottom = insets.systemWindowInsetBottom + dp(16)
                view.setPadding(dp(20), top, dp(20), bottom)
                insets
            }
        }

        val title = TextView(this).apply {
            text = "Gleam Recovery Mode"
            setTextColor(Color.parseColor("#FFD54F"))
            textSize = 22f
            setTypeface(typeface, Typeface.BOLD)
        }
        root.addView(title)

        val subtitle = TextView(this).apply {
            text = "Gleam caught an unexpected error instead of closing silently. " +
                "You can launch directly in Safe Mode (lightweight rendering, offline play) " +
                "or copy the error trace below."
            setTextColor(Color.parseColor("#CBD5E1"))
            textSize = 14f
            setPadding(0, dp(8), 0, dp(14))
        }
        root.addView(subtitle)

        val traceBoxBg = GradientDrawable().apply {
            setColor(Color.parseColor("#131C33"))
            cornerRadius = dp(12).toFloat()
            setStroke(dp(1), Color.parseColor("#334155"))
        }

        val scroll = ScrollView(this).apply {
            background = traceBoxBg
            setPadding(dp(12), dp(12), dp(12), dp(12))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                0,
                1f,
            )
        }

        val traceText = TextView(this).apply {
            text = trace
            setTextColor(Color.parseColor("#93C5FD"))
            textSize = 11.5f
            typeface = Typeface.MONOSPACE
            setTextIsSelectable(true)
        }
        scroll.addView(traceText)
        root.addView(scroll)

        val spacer = View(this).apply {
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                dp(14),
            )
        }
        root.addView(spacer)

        val safeModeBtn = createButton(
            label = "Launch in Safe Mode (Recommended)",
            bgHex = "#10B981",
            fgHex = "#062019",
        ) {
            relaunchMain(safeMode = true)
        }
        root.addView(safeModeBtn)

        val row = LinearLayout(this).apply {
            orientation = LinearLayout.HORIZONTAL
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            ).apply {
                topMargin = dp(10)
            }
        }

        val copyBtn = createButton(
            label = "Copy Error Log",
            bgHex = "#2563EB",
            fgHex = "#FFFFFF",
        ) {
            try {
                val cm = getSystemService(Context.CLIPBOARD_SERVICE) as? ClipboardManager
                cm?.setPrimaryClip(ClipData.newPlainText("Gleam Crash Log", trace))
                Toast.makeText(this, "Crash log copied", Toast.LENGTH_SHORT).show()
            } catch (_: Throwable) {
                Toast.makeText(this, "Could not copy log", Toast.LENGTH_SHORT).show()
            }
        }
        (copyBtn.layoutParams as LinearLayout.LayoutParams).apply {
            width = 0
            weight = 1f
            marginEnd = dp(6)
        }

        val retryBtn = createButton(
            label = "Retry Normal",
            bgHex = "#334155",
            fgHex = "#F8FAFC",
        ) {
            relaunchMain(safeMode = false)
        }
        (retryBtn.layoutParams as LinearLayout.LayoutParams).apply {
            width = 0
            weight = 1f
            marginStart = dp(6)
        }

        row.addView(copyBtn)
        row.addView(retryBtn)
        root.addView(row)

        setContentView(root)
    }

    private fun relaunchMain(safeMode: Boolean) {
        val intent = Intent(this, MainActivity::class.java).apply {
            addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TASK)
            putExtra(GleamApplication.EXTRA_SAFE_MODE_ACTION, if (safeMode) "enable" else "clear")
        }
        startActivity(intent)
        finish()
    }

    private fun createButton(
        label: String,
        bgHex: String,
        fgHex: String,
        onClick: () -> Unit,
    ): Button {
        val bg = GradientDrawable().apply {
            setColor(Color.parseColor(bgHex))
            cornerRadius = dp(12).toFloat()
        }
        return Button(this).apply {
            text = label
            isAllCaps = false
            textSize = 14f
            setTypeface(typeface, Typeface.BOLD)
            setTextColor(Color.parseColor(fgHex))
            background = bg
            gravity = Gravity.CENTER
            setPadding(dp(12), dp(12), dp(12), dp(12))
            layoutParams = LinearLayout.LayoutParams(
                ViewGroup.LayoutParams.MATCH_PARENT,
                ViewGroup.LayoutParams.WRAP_CONTENT,
            )
            setOnClickListener { onClick() }
        }
    }

    private fun dp(value: Int): Int =
        (value * resources.displayMetrics.density).toInt()
}
