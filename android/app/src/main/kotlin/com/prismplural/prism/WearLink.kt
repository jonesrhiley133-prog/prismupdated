package com.prismplural.prism

import android.content.Context
import com.google.android.gms.wearable.MessageEvent
import com.google.android.gms.wearable.PutDataMapRequest
import com.google.android.gms.wearable.Wearable
import com.google.android.gms.wearable.WearableListenerService

/**
 * The Wear OS companion: the phone shares the same snapshot its Quick
 * Settings tile shows, and the watch asks it to log switches. Without a
 * paired watch (or Google Play services) these calls do nothing.
 */
object WearLink {
    const val PATH_FRONT = "/prism/front"
    const val PATH_SWITCH = "/prism/switch"
    const val SOURCE_ID = -7318

    fun push(context: Context, json: String) {
        try {
            val req = PutDataMapRequest.create(PATH_FRONT).apply {
                dataMap.putString("json", json)
                // Changes every time, so the watch always hears about it.
                dataMap.putLong("at", System.currentTimeMillis())
            }.asPutDataRequest().setUrgent()
            Wearable.getDataClient(context).putDataItem(req).addOnFailureListener { }
        } catch (_: Exception) {
        }
    }
}

/** Switches logged on the watch. Queued with their time if Prism is closed. */
class PrismWearService : WearableListenerService() {
    override fun onMessageReceived(event: MessageEvent) {
        if (event.path != WearLink.PATH_SWITCH) return
        val id = String(event.data).trim()
        if (id.isEmpty() || !id.matches(Regex("[A-Za-z0-9_-]{1,80}"))) return
        PrismWidgets.handleDataAction(this, WearLink.SOURCE_ID, "tilefront:$id:${System.currentTimeMillis()}", null)
        FrontTile.markOptimistic(this, id)
        FrontTile.requestRefresh(this)
        FrontTile.load(this)?.let { WearLink.push(this, it.toString()) }
    }
}
