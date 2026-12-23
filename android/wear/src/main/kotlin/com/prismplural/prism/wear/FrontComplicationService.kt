package com.prismplural.prism.wear

import android.app.PendingIntent
import android.content.Intent
import androidx.wear.watchface.complications.data.ComplicationData
import androidx.wear.watchface.complications.data.ComplicationType
import androidx.wear.watchface.complications.data.LongTextComplicationData
import androidx.wear.watchface.complications.data.PlainComplicationText
import androidx.wear.watchface.complications.data.ShortTextComplicationData
import androidx.wear.watchface.complications.datasource.ComplicationDataSourceService
import androidx.wear.watchface.complications.datasource.ComplicationRequest

/** "Who's fronting" for watch faces. Tapping it opens Prism on the watch. */
class FrontComplicationService : ComplicationDataSourceService() {
    override fun onComplicationRequest(request: ComplicationRequest, listener: ComplicationRequestListener) {
        val s = WearState.load(this)
        val fronting = s?.optString("fronting", "").orEmpty()
        val text = fronting.ifEmpty { "—" }
        listener.onComplicationData(build(request.complicationType, text, tap()))
    }

    override fun getPreviewData(type: ComplicationType): ComplicationData? = build(type, "Ivy", null)

    private fun tap(): PendingIntent = PendingIntent.getActivity(
        this,
        0,
        Intent(this, WearMainActivity::class.java).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK),
        PendingIntent.FLAG_IMMUTABLE or PendingIntent.FLAG_UPDATE_CURRENT,
    )

    private fun build(type: ComplicationType, text: String, tap: PendingIntent?): ComplicationData? {
        val desc = PlainComplicationText.Builder(getString(R.string.fronting) + ": " + text).build()
        return when (type) {
            ComplicationType.SHORT_TEXT -> {
                // Short text fits about seven characters: the first name.
                val short = text.substringBefore(',').take(7)
                ShortTextComplicationData.Builder(PlainComplicationText.Builder(short).build(), desc)
                    .setTitle(PlainComplicationText.Builder("⟁").build())
                    .apply { tap?.let { setTapAction(it) } }
                    .build()
            }
            ComplicationType.LONG_TEXT ->
                LongTextComplicationData.Builder(PlainComplicationText.Builder(text).build(), desc)
                    .setTitle(PlainComplicationText.Builder(getString(R.string.fronting)).build())
                    .apply { tap?.let { setTapAction(it) } }
                    .build()
            else -> null
        }
    }
}
