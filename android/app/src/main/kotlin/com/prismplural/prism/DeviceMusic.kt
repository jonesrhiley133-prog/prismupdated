package com.prismplural.prism

import android.content.ContentUris
import android.content.Context
import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.MediaStore
import android.util.Size
import io.flutter.plugin.common.MethodChannel
import java.io.ByteArrayOutputStream
import java.util.concurrent.Executors

/**
 * Music already on the phone, read from Android's media index (MediaStore)
 * after the person allows access. Nothing is copied: songs play from their
 * own place through their content:// address.
 */
object DeviceMusic {
    private val io = Executors.newSingleThreadExecutor()
    private val main = Handler(Looper.getMainLooper())

    fun handle(context: Context, method: String, args: Map<*, *>?, result: MethodChannel.Result) {
        when (method) {
            "sdk" -> result.success(Build.VERSION.SDK_INT)
            "scan" -> io.execute {
                val out = try {
                    scan(context)
                } catch (e: SecurityException) {
                    main.post { result.error("denied", e.message, null) }
                    return@execute
                } catch (e: Exception) {
                    main.post { result.error("failed", e.message, null) }
                    return@execute
                }
                main.post { result.success(out) }
            }
            "art" -> io.execute {
                @Suppress("UNCHECKED_CAST")
                val ids = (args?.get("ids") as? List<Any?>)?.mapNotNull { (it as? Number)?.toLong() } ?: emptyList()
                val out = HashMap<String, ByteArray>()
                for (id in ids) {
                    art(context, id)?.let { out[id.toString()] = it }
                }
                main.post { result.success(out) }
            }
            else -> result.notImplemented()
        }
    }

    private fun scan(context: Context): List<Map<String, Any?>> {
        val collection = MediaStore.Audio.Media.EXTERNAL_CONTENT_URI
        val cols = mutableListOf(
            MediaStore.Audio.Media._ID,
            MediaStore.Audio.Media.TITLE,
            MediaStore.Audio.Media.ARTIST,
            MediaStore.Audio.Media.ALBUM,
            MediaStore.Audio.Media.ALBUM_ID,
            MediaStore.Audio.Media.DURATION,
            MediaStore.Audio.Media.DATE_ADDED,
            MediaStore.Audio.Media.YEAR,
            MediaStore.Audio.Media.DISPLAY_NAME,
        )
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) cols += MediaStore.Audio.Media.RELATIVE_PATH
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) cols += MediaStore.Audio.Media.GENRE
        val out = ArrayList<Map<String, Any?>>()
        context.contentResolver.query(
            collection,
            cols.toTypedArray(),
            "${MediaStore.Audio.Media.IS_MUSIC} != 0",
            null,
            "${MediaStore.Audio.Media.DATE_ADDED} DESC",
        )?.use { c ->
            fun str(name: String): String? {
                val i = c.getColumnIndex(name)
                return if (i < 0 || c.isNull(i)) null else c.getString(i)
            }
            fun num(name: String): Long {
                val i = c.getColumnIndex(name)
                return if (i < 0 || c.isNull(i)) 0L else c.getLong(i)
            }
            while (c.moveToNext()) {
                val id = num(MediaStore.Audio.Media._ID)
                val artist = str(MediaStore.Audio.Media.ARTIST)
                out += mapOf(
                    "id" to id,
                    "uri" to ContentUris.withAppendedId(collection, id).toString(),
                    "title" to (str(MediaStore.Audio.Media.TITLE) ?: str(MediaStore.Audio.Media.DISPLAY_NAME) ?: ""),
                    "artist" to (if (artist == null || artist == "<unknown>") "" else artist),
                    "album" to (str(MediaStore.Audio.Media.ALBUM) ?: ""),
                    "albumId" to num(MediaStore.Audio.Media.ALBUM_ID),
                    "duration" to num(MediaStore.Audio.Media.DURATION),
                    "added" to num(MediaStore.Audio.Media.DATE_ADDED),
                    "year" to num(MediaStore.Audio.Media.YEAR),
                    "folder" to (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) str(MediaStore.Audio.Media.RELATIVE_PATH) else null),
                    "genre" to (if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) str(MediaStore.Audio.Media.GENRE) else null),
                )
            }
        }
        return out
    }

    /** A cover for song [id] as JPEG bytes, or null when it has none. */
    private fun art(context: Context, id: Long): ByteArray? {
        val uri = ContentUris.withAppendedId(MediaStore.Audio.Media.EXTERNAL_CONTENT_URI, id)
        val bmp: Bitmap? = try {
            if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
                context.contentResolver.loadThumbnail(uri, Size(512, 512), null)
            } else {
                val albumId = context.contentResolver.query(uri, arrayOf(MediaStore.Audio.Media.ALBUM_ID), null, null, null)?.use { c ->
                    if (c.moveToFirst()) c.getLong(0) else null
                } ?: return null
                val art = ContentUris.withAppendedId(Uri.parse("content://media/external/audio/albumart"), albumId)
                context.contentResolver.openInputStream(art)?.use { BitmapFactory.decodeStream(it) }
            }
        } catch (e: Exception) {
            null
        }
        bmp ?: return null
        val stream = ByteArrayOutputStream()
        bmp.compress(Bitmap.CompressFormat.JPEG, 85, stream)
        return stream.toByteArray()
    }
}
