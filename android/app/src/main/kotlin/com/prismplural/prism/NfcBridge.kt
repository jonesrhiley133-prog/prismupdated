package com.prismplural.prism

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.nfc.NdefMessage
import android.nfc.NdefRecord
import android.nfc.NfcAdapter
import android.nfc.Tag
import android.nfc.tech.Ndef
import android.nfc.tech.NdefFormatable
import android.os.Handler
import android.os.Looper
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel

/**
 * NFC stickers. A Prism sticker holds only a link like
 * `prismtag://t/<id>` plus an Android app record, so tapping it opens
 * Prism even when it's closed; what the sticker does is kept in Prism,
 * never on the sticker.
 *
 * Writing uses reader mode while the "hold your phone to the sticker"
 * sheet is open.
 */
class NfcBridge(private val activity: Activity) {
    private val main = Handler(Looper.getMainLooper())
    private var pending: MethodChannel.Result? = null
    private val adapter: NfcAdapter? get() = NfcAdapter.getDefaultAdapter(activity)

    fun handle(method: String, args: Map<*, *>?, result: MethodChannel.Result) {
        when (method) {
            "status" -> result.success(
                mapOf("supported" to (adapter != null), "enabled" to (adapter?.isEnabled == true)),
            )
            "openSettings" -> {
                try {
                    activity.startActivity(Intent(Settings.ACTION_NFC_SETTINGS))
                } catch (_: Exception) {
                    activity.startActivity(Intent(Settings.ACTION_WIRELESS_SETTINGS))
                }
                result.success(true)
            }
            "write" -> {
                val uri = args?.get("uri") as? String
                val a = adapter
                if (uri == null || a == null) {
                    result.success("unsupported")
                    return
                }
                if (!a.isEnabled) {
                    result.success("off")
                    return
                }
                finish("cancelled")
                pending = result
                val flags = NfcAdapter.FLAG_READER_NFC_A or NfcAdapter.FLAG_READER_NFC_B or
                    NfcAdapter.FLAG_READER_NFC_F or NfcAdapter.FLAG_READER_NFC_V
                a.enableReaderMode(activity, { tag -> finish(write(tag, uri)) }, flags, null)
            }
            "cancel" -> {
                finish("cancelled")
                result.success(true)
            }
            else -> result.notImplemented()
        }
    }

    private fun write(tag: Tag, uri: String): String {
        val message = NdefMessage(
            arrayOf(
                NdefRecord.createUri(Uri.parse(uri)),
                NdefRecord.createApplicationRecord(activity.packageName),
            ),
        )
        return try {
            val ndef = Ndef.get(tag)
            if (ndef != null) {
                ndef.connect()
                try {
                    when {
                        !ndef.isWritable -> "readonly"
                        ndef.maxSize < message.toByteArray().size -> "toosmall"
                        else -> {
                            ndef.writeNdefMessage(message)
                            "ok"
                        }
                    }
                } finally {
                    try { ndef.close() } catch (_: Exception) {}
                }
            } else {
                val f = NdefFormatable.get(tag) ?: return "unsupported_tag"
                f.connect()
                try {
                    f.format(message)
                    "ok"
                } finally {
                    try { f.close() } catch (_: Exception) {}
                }
            }
        } catch (_: Exception) {
            "error"
        }
    }

    private fun finish(outcome: String) {
        val r = pending ?: return
        pending = null
        main.post {
            try { adapter?.disableReaderMode(activity) } catch (_: Exception) {}
            r.success(outcome)
        }
    }

    fun onPause() = finish("cancelled")

    companion object {
        const val SCHEME = "prismtag"

        /** The sticker id in a tag intent, or null if it isn't a Prism sticker. */
        fun stickerId(intent: Intent?): String? {
            if (intent?.action != NfcAdapter.ACTION_NDEF_DISCOVERED && intent?.action != Intent.ACTION_VIEW) return null
            val data = intent.data ?: return null
            if (data.scheme != SCHEME || data.host != "t") return null
            return data.lastPathSegment?.takeIf { it.matches(Regex("[A-Za-z0-9-]{4,64}")) }
        }
    }
}
