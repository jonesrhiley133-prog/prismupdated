package com.prismplural.prism.wear

import android.Manifest
import android.app.Activity
import android.content.pm.PackageManager
import android.graphics.Color
import android.graphics.Typeface
import android.graphics.drawable.GradientDrawable
import android.os.Build
import android.os.Bundle
import android.view.Gravity
import android.view.View
import android.widget.LinearLayout
import android.widget.ScrollView
import android.widget.TextView

/**
 * Who's fronting, and a list to log a switch from the wrist. The list is
 * what the phone suggests (current fronters, then recent ones).
 */
class WearMainActivity : Activity() {
    private lateinit var list: LinearLayout
    private lateinit var scroll: ScrollView
    private var status: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        scroll = ScrollView(this).apply {
            isFillViewport = true
            isVerticalScrollBarEnabled = true
            setBackgroundColor(Color.BLACK)
        }
        list = LinearLayout(this).apply {
            orientation = LinearLayout.VERTICAL
            gravity = Gravity.CENTER_HORIZONTAL
            // Room for round screens.
            val side = (resources.displayMetrics.widthPixels * 0.12).toInt()
            setPadding(side, (resources.displayMetrics.heightPixels * 0.12).toInt(), side, (resources.displayMetrics.heightPixels * 0.2).toInt())
        }
        scroll.addView(list)
        setContentView(scroll)
        render()
    }

    override fun onResume() {
        super.onResume()
        current = this
        // Rotary crown scrolls the focused list.
        scroll.requestFocus()
        WearState.refresh(this) { runOnUiThread { render() } }
    }

    override fun onPause() {
        if (current == this) current = null
        super.onPause()
    }

    private fun dp(v: Int) = (v * resources.displayMetrics.density).toInt()

    private fun text(s: String, size: Float, color: Int = Color.WHITE, bold: Boolean = false) = TextView(this).apply {
        text = s
        textSize = size
        setTextColor(color)
        gravity = Gravity.CENTER
        if (bold) typeface = Typeface.DEFAULT_BOLD
    }

    private fun pill(label: String, on: Boolean, click: () -> Unit) = TextView(this).apply {
        text = label
        textSize = 15f
        gravity = Gravity.CENTER
        setTextColor(if (on) Color.BLACK else Color.WHITE)
        setPadding(dp(14), dp(10), dp(14), dp(10))
        background = GradientDrawable().apply {
            cornerRadius = dp(24).toFloat()
            setColor(if (on) ACCENT else Color.parseColor("#2B2B33"))
        }
        isClickable = true
        isFocusable = true
        setOnClickListener { click() }
        layoutParams = LinearLayout.LayoutParams(LinearLayout.LayoutParams.MATCH_PARENT, LinearLayout.LayoutParams.WRAP_CONTENT).apply {
            topMargin = dp(6)
        }
    }

    fun render() {
        list.removeAllViews()
        val s = WearState.load(this)
        list.addView(text(getString(R.string.fronting), 12f, Color.parseColor("#9AA3C7")))
        if (s == null) {
            list.addView(text(getString(R.string.waiting), 14f).apply { setPadding(0, dp(8), 0, 0) })
            return
        }
        val fronting = s.optString("fronting", "")
        list.addView(text(fronting.ifEmpty { getString(R.string.nobody) }, 18f, bold = true).apply { setPadding(0, dp(2), 0, dp(10)) })
        status?.let { list.addView(text(it, 12f, ACCENT).apply { setPadding(0, 0, 0, dp(6)) }) }
        list.addView(text(getString(R.string.switch_to), 12f, Color.parseColor("#9AA3C7")))
        val members = s.optJSONArray("members")
        if (members != null) {
            for (i in 0 until members.length()) {
                val m = members.optJSONObject(i) ?: continue
                val id = m.optString("id", "")
                if (id.isEmpty()) continue
                val name = listOf(m.optString("emoji", ""), m.optString("name", "?")).filter { it.isNotEmpty() }.joinToString(" ")
                list.addView(pill(name, m.optBoolean("fronting", false)) { switchTo(id) })
            }
        }
        // Gentle check-ins.
        val hours = WearState.checkInHours(this)
        list.addView(View(this).apply { layoutParams = LinearLayout.LayoutParams(1, dp(16)) })
        list.addView(text(getString(R.string.checkins), 12f, Color.parseColor("#9AA3C7")))
        val label = if (hours == 0) getString(R.string.checkins_off) else getString(R.string.checkins_every, hours)
        list.addView(pill(label, hours > 0) { cycleCheckIns() })
    }

    private fun switchTo(id: String) {
        status = null
        WearState.sendSwitch(this, id) { ok ->
            runOnUiThread {
                status = getString(if (ok) R.string.sent else R.string.no_phone)
                if (ok) markLocally(id)
                render()
            }
        }
    }

    /** Shows the switch straight away; the phone sends the real state soon. */
    private fun markLocally(id: String) {
        val s = WearState.load(this) ?: return
        val members = s.optJSONArray("members") ?: return
        val replace = s.optBoolean("replace", true)
        var name = ""
        for (i in 0 until members.length()) {
            val m = members.optJSONObject(i) ?: continue
            if (m.optString("id") == id) {
                m.put("fronting", true)
                name = m.optString("name", "")
            } else if (replace) {
                m.put("fronting", false)
            }
        }
        val now = s.optString("fronting", "")
        s.put("fronting", if (replace || now.isEmpty()) name else if (now.contains(name)) now else "$now, $name")
        WearState.save(this, s.toString())
    }

    private fun cycleCheckIns() {
        val next = when (WearState.checkInHours(this)) {
            0 -> 2
            2 -> 3
            3 -> 4
            else -> 0
        }
        if (next > 0 && Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED
        ) {
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 1)
        }
        WearState.setCheckInHours(this, next)
        CheckIns.schedule(this)
        render()
    }

    companion object {
        private val ACCENT = Color.parseColor("#8FA8FF")
        var current: WearMainActivity? = null
    }
}
