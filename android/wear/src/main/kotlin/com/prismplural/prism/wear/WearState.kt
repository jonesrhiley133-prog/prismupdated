package com.prismplural.prism.wear

import android.content.ComponentName
import android.content.Context
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceUpdateRequester
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.Wearable
import org.json.JSONObject

/**
 * What the phone last sent: the same snapshot its Quick Settings tile uses
 * ({ fronting, members: [{id, name, emoji, fronting}], ... }).
 */
object WearState {
    const val PATH_FRONT = "/prism/front"
    const val PATH_SWITCH = "/prism/switch"
    private const val PREFS = "prism_wear"

    private fun prefs(c: Context) = c.getSharedPreferences(PREFS, Context.MODE_PRIVATE)

    fun load(c: Context): JSONObject? = prefs(c).getString("snapshot", null)?.let {
        try { JSONObject(it) } catch (_: Exception) { null }
    }

    fun save(c: Context, json: String) {
        prefs(c).edit().putString("snapshot", json).apply()
        ComplicationDataSourceUpdateRequester
            .create(c, ComponentName(c, FrontComplicationService::class.java))
            .requestUpdateAll()
    }

    /** Fetches the phone's latest snapshot (in case an update was missed). */
    fun refresh(c: Context, done: () -> Unit) {
        Wearable.getDataClient(c).dataItems
            .addOnSuccessListener { items ->
                for (item in items) {
                    if (item.uri.path == PATH_FRONT) {
                        DataMapItem.fromDataItem(item).dataMap.getString("json")?.let { save(c, it) }
                    }
                }
                items.release()
                done()
            }
            .addOnFailureListener { done() }
    }

    /** Asks the phone to log [memberId] as fronting. */
    fun sendSwitch(c: Context, memberId: String, result: (Boolean) -> Unit) {
        Wearable.getNodeClient(c).connectedNodes
            .addOnSuccessListener { nodes ->
                if (nodes.isEmpty()) {
                    result(false)
                    return@addOnSuccessListener
                }
                var sent = false
                var left = nodes.size
                for (n in nodes) {
                    Wearable.getMessageClient(c).sendMessage(n.id, PATH_SWITCH, memberId.toByteArray())
                        .addOnCompleteListener { t ->
                            if (t.isSuccessful) sent = true
                            if (--left == 0) result(sent)
                        }
                }
            }
            .addOnFailureListener { result(false) }
    }

    fun checkInHours(c: Context) = prefs(c).getInt("checkins", 0)
    fun setCheckInHours(c: Context, h: Int) = prefs(c).edit().putInt("checkins", h).apply()
}
