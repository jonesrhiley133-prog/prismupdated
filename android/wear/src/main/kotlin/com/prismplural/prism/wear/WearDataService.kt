package com.prismplural.prism.wear

import com.google.android.gms.wearable.DataEvent
import com.google.android.gms.wearable.DataEventBuffer
import com.google.android.gms.wearable.DataMapItem
import com.google.android.gms.wearable.WearableListenerService

/** Receives who's fronting from the phone. */
class WearDataService : WearableListenerService() {
    override fun onDataChanged(events: DataEventBuffer) {
        for (e in events) {
            if (e.type == DataEvent.TYPE_CHANGED && e.dataItem.uri.path == WearState.PATH_FRONT) {
                DataMapItem.fromDataItem(e.dataItem).dataMap.getString("json")?.let { WearState.save(this, it) }
            }
        }
        WearMainActivity.current?.runOnUiThread { WearMainActivity.current?.render() }
    }
}
