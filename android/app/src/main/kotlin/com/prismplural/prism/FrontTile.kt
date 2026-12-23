package com.prismplural.prism

import android.app.AlertDialog
import android.app.PendingIntent
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.drawable.Icon
import android.os.Build
import android.service.quicksettings.Tile
import android.service.quicksettings.TileService
import android.view.ContextThemeWrapper
import org.json.JSONObject

/**
 * Quick Settings tile: shows who is fronting. Tapping it lists the people
 * Prism suggests (recent fronters first); picking one logs the switch,
 * even while Prism is closed (the switch is queued with its time and
 * logged the next time Prism runs). "Everyone…" and a long-press open
 * Prism's full front picker.
 *
 * Prism hands over what to show with [save] whenever fronting changes.
 */
class FrontTileService : TileService() {
    override fun onStartListening() {
        super.onStartListening()
        refresh()
    }

    private fun refresh() {
        val tile = qsTile ?: return
        val s = FrontTile.load(this)
        val fronting = s?.optString("fronting", "").orEmpty()
        tile.label = s?.optString("label", "")?.takeIf { it.isNotEmpty() } ?: getString(R.string.front_tile_label)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            tile.subtitle = fronting.ifEmpty { s?.optString("nobody", "") ?: "" }
        }
        tile.state = if (fronting.isNotEmpty()) Tile.STATE_ACTIVE else Tile.STATE_INACTIVE
        tile.icon = Icon.createWithResource(this, R.drawable.ic_stat_fronting_person)
        tile.contentDescription = listOf(tile.label, fronting).filter { it.isNotEmpty() }.joinToString(": ")
        tile.updateTile()
    }

    override fun onClick() {
        super.onClick()
        val s = FrontTile.load(this)
        val members = s?.optJSONArray("members")
        if (members == null || members.length() == 0 || isLocked) {
            openPicker()
            return
        }
        val ids = mutableListOf<String>()
        val names = mutableListOf<String>()
        for (i in 0 until members.length()) {
            val m = members.optJSONObject(i) ?: continue
            val id = m.optString("id", "")
            if (id.isEmpty()) continue
            ids.add(id)
            val emoji = m.optString("emoji", "")
            val mark = if (m.optBoolean("fronting", false)) "  ✓" else ""
            names.add(listOf(emoji, m.optString("name", "?")).filter { it.isNotEmpty() }.joinToString(" ") + mark)
        }
        val more = s.optString("more", "").ifEmpty { getString(R.string.front_tile_more) }
        names.add(more)
        val themed = ContextThemeWrapper(this, android.R.style.Theme_DeviceDefault_Dialog_Alert)
        val dialog = AlertDialog.Builder(themed)
            .setTitle(s.optString("title", "").ifEmpty { getString(R.string.front_tile_title) })
            .setItems(names.toTypedArray()) { d, which ->
                d.dismiss()
                if (which >= ids.size) {
                    openPicker()
                } else {
                    val id = ids[which]
                    PrismWidgets.handleDataAction(this, FrontTile.SOURCE_ID, "tilefront:$id:${System.currentTimeMillis()}", null)
                    FrontTile.markOptimistic(this, id)
                    refresh()
                }
            }
            .setNegativeButton(android.R.string.cancel, null)
            .create()
        showDialog(dialog)
    }

    private fun openPicker() {
        val i = FrontTile.pickerIntent(this)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE) {
            startActivityAndCollapse(
                PendingIntent.getActivity(this, 7316, i, PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT),
            )
        } else {
            @Suppress("DEPRECATION")
            startActivityAndCollapse(i)
        }
    }
}

object FrontTile {
    /** The widget id quick actions from the tile are reported with. */
    const val SOURCE_ID = -7316
    private const val PREFS = "prism_front_tile"
    private const val KEY = "snapshot"

    fun load(context: Context): JSONObject? =
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).getString(KEY, null)?.let {
            try { JSONObject(it) } catch (_: Exception) { null }
        }

    fun save(context: Context, json: String) {
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, json).apply()
        requestRefresh(context)
        WearLink.push(context, json)
    }

    fun requestRefresh(context: Context) {
        try {
            TileService.requestListeningState(context, ComponentName(context, FrontTileService::class.java))
        } catch (_: Exception) {
        }
    }

    /** Shows the picked member as fronting until Prism sends the real state. */
    fun markOptimistic(context: Context, id: String) {
        val s = load(context) ?: return
        val members = s.optJSONArray("members") ?: return
        for (i in 0 until members.length()) {
            val m = members.optJSONObject(i) ?: continue
            if (m.optString("id") == id) {
                val replace = s.optBoolean("replace", true)
                val name = m.optString("name", "")
                val now = s.optString("fronting", "")
                s.put("fronting", if (replace || now.isEmpty()) name else "$now, $name")
                m.put("fronting", true)
            }
        }
        context.getSharedPreferences(PREFS, Context.MODE_PRIVATE).edit().putString(KEY, s.toString()).apply()
    }

    fun pickerIntent(context: Context): Intent =
        Intent(context, MainActivity::class.java)
            .addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_SINGLE_TOP)
            .putExtra(PrismWidgets.EXTRA_ACTION, "front:switch")
            .putExtra(PrismWidgets.EXTRA_WIDGET_ID, SOURCE_ID)
}
