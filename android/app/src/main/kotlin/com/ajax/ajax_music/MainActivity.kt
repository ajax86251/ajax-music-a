package com.ajax.ajax_music

import android.app.Activity
import android.content.Intent
import android.media.MediaMetadataRetriever
import android.net.Uri
import androidx.documentfile.provider.DocumentFile
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.FileInputStream
import java.nio.ByteBuffer
import java.nio.charset.Charset
import java.nio.charset.CharacterCodingException
import java.nio.charset.CodingErrorAction
import java.util.concurrent.Executors

/**
 * SAF 桥接（claude.md §3.1 / §3.4 / §4）
 * - pickMusicFolder: ACTION_OPEN_DOCUMENT_TREE + takePersistableUriPermission
 * - scanFolder: DocumentFile 递归遍历（深度上限 6）+ MediaMetadataRetriever 读取元数据/封面
 * - hasPermission / releasePermission: 持久化权限校验与释放
 */
class MainActivity : AudioServiceActivity() {
    private val channelName = "com.ajax.music/saf"
    private var pendingResult: MethodChannel.Result? = null
    private val executor = Executors.newSingleThreadExecutor()

    private val audioExtensions = setOf("mp3", "flac", "wav", "m4a", "aac", "ogg", "opus", "wma", "aiff")

    /** 同目录常见封面文件名（内嵌封面缺失时的兜底，大小写不敏感） */
    private val coverNames = setOf(
        "cover.jpg", "cover.png", "folder.jpg", "folder.png",
        "album.jpg", "album.png", "front.jpg", "front.png",
        "albumart.jpg", "albumart.png", "封面.jpg", "封面.png"
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName).setMethodCallHandler { call, result ->
            when (call.method) {
                "pickMusicFolder" -> {
                    if (pendingResult != null) {
                        result.error("BUSY", "上一个选择尚未完成", null)
                        return@setMethodCallHandler
                    }
                    pendingResult = result
                    val intent = Intent(Intent.ACTION_OPEN_DOCUMENT_TREE)
                    intent.addFlags(
                        Intent.FLAG_GRANT_READ_URI_PERMISSION or
                            Intent.FLAG_GRANT_PERSISTABLE_URI_PERMISSION
                    )
                    startActivityForResult(intent, REQ_PICK_FOLDER)
                }
                "scanFolder" -> {
                    val uri = call.argument<String>("uri")?.let { Uri.parse(it) }
                    if (uri == null) {
                        result.error("BAD_URI", "uri 为空", null)
                        return@setMethodCallHandler
                    }
                    // 扫描 + 元数据读取较重，放后台线程，避免 ANR（claude.md §27）
                    executor.execute {
                        try {
                            val files = scanWithMetadata(uri)
                            runOnUiThread { result.success(files) }
                        } catch (e: Exception) {
                            runOnUiThread { result.error("SCAN_FAILED", e.message, null) }
                        }
                    }
                }
                "hasPermission" -> {
                    val uri = call.argument<String>("uri")?.let { Uri.parse(it) }
                    result.success(uri != null && hasPermission(uri))
                }
                "readTextFile" -> {
                    val uri = call.argument<String>("uri")?.let { Uri.parse(it) }
                    if (uri == null) {
                        result.error("BAD_URI", "uri 为空", null)
                        return@setMethodCallHandler
                    }
                    executor.execute {
                        val text = readTextFile(uri)
                        runOnUiThread { result.success(text) }
                    }
                }
                "releasePermission" -> {
                    val uri = call.argument<String>("uri")?.let { Uri.parse(it) }
                    if (uri != null) {
                        try {
                            contentResolver.releasePersistableUriPermission(
                                uri, Intent.FLAG_GRANT_READ_URI_PERMISSION
                            )
                        } catch (_: Exception) {
                        }
                    }
                    result.success(true)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != REQ_PICK_FOLDER) return
        val result = pendingResult ?: return
        pendingResult = null

        if (resultCode != Activity.RESULT_OK || data?.data == null) {
            result.success(null) // 用户取消
            return
        }
        val uri = data.data!!
        try {
            contentResolver.takePersistableUriPermission(uri, Intent.FLAG_GRANT_READ_URI_PERMISSION)
        } catch (_: Exception) {
            // 部分提供方不支持持久化，忽略；hasPermission 会校验
        }
        val name = DocumentFile.fromTreeUri(this, uri)?.name
            ?: uri.lastPathSegment
            ?: "Music"
        result.success(mapOf("uri" to uri.toString(), "name" to name))
    }

    override fun onDestroy() {
        executor.shutdown()
        super.onDestroy()
    }

    private fun hasPermission(uri: Uri): Boolean =
        contentResolver.persistedUriPermissions.any { it.uri.toString() == uri.toString() }

    private fun scanWithMetadata(treeUri: Uri): List<Map<String, Any?>> {
        val root = DocumentFile.fromTreeUri(this, treeUri) ?: return emptyList()
        val out = mutableListOf<Map<String, Any?>>()
        walk(root, out, 0)
        return out
    }

    private fun walk(doc: DocumentFile, out: MutableList<Map<String, Any?>>, depth: Int) {
        if (depth > MAX_DEPTH) return
        for (child in doc.listFiles()) {
            if (child.isDirectory) {
                walk(child, out, depth + 1)
            } else if (child.isFile) {
                val name = child.name ?: continue
                val ext = name.substringAfterLast('.', "").lowercase()
                if (ext in audioExtensions) out.add(readMetadata(child, doc))
            }
        }
    }

    /** MediaMetadataRetriever 支持 content:// URI，可直接读取元数据与内嵌封面 */
    private fun readMetadata(file: DocumentFile, dir: DocumentFile): Map<String, Any?> {
        val retriever = MediaMetadataRetriever()
        val map = mutableMapOf<String, Any?>(
            "uri" to file.uri.toString(),
            "name" to (file.name ?: ""),
            "size" to file.length(),
            "lastModified" to file.lastModified(),
        )
        // 同目录同名 .lrc 边车歌词（claude.md §13.3，扩展名大小写不敏感）
        val baseName = file.name?.substringBeforeLast('.') ?: ""
        val lrc = dir.listFiles().firstOrNull { f ->
            f.isFile && f.name?.equals("$baseName.lrc", ignoreCase = true) == true
        }
        if (lrc != null) map["lrcUri"] = lrc.uri.toString()
        try {
            retriever.setDataSource(this, file.uri)
            map["title"] = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_TITLE)
            map["artist"] = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ARTIST)
            map["album"] = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUM)
            map["albumArtist"] = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_ALBUMARTIST)
            map["genre"] = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_GENRE)
            map["trackNumber"] =
                retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_CD_TRACK_NUMBER)
                    ?.substringBefore('/')?.toIntOrNull() ?: 0
            map["discNumber"] =
                retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DISC_NUMBER)
                    ?.substringBefore('/')?.toIntOrNull() ?: 0
            map["durationMs"] =
                retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)
                    ?.toLongOrNull() ?: 0L
            map["artwork"] = retriever.embeddedPicture ?: findFolderCover(dir)
            // 内嵌歌词（尽力提取，任何失败都静默忽略，不影响扫描）
            val embeddedLyrics = extractEmbeddedLyrics(file.uri, file.name ?: "")
            if (!embeddedLyrics.isNullOrBlank()) map["embeddedLyrics"] = embeddedLyrics
        } catch (e: Exception) {
            // 单文件读取失败不影响整体扫描（claude.md §32）
            map["metadataError"] = e.message ?: e.javaClass.simpleName
        } finally {
            retriever.release()
        }
        return map
    }

    /** 读取文本文件（限制大小，防止超大文件拖垮内存） */
    private fun readTextFile(uri: Uri): String? {
        return try {
            val stream = contentResolver.openInputStream(uri) ?: return null
            stream.use { s ->
                val bytes = s.readBytes()
                if (bytes.size > MAX_TEXT_BYTES) null else decodeLyricsText(bytes)
            }
        } catch (_: Exception) {
            null
        }
    }

    /** 歌词文本解码：优先 UTF-8（含 BOM），失败时回退 GBK，兼容常见中文 .lrc */
    private fun decodeLyricsText(bytes: ByteArray): String {
        if (bytes.size >= 3 &&
            bytes[0] == 0xEF.toByte() &&
            bytes[1] == 0xBB.toByte() &&
            bytes[2] == 0xBF.toByte()
        ) {
            return String(bytes, 3, bytes.size - 3, Charsets.UTF_8)
        }
        return try {
            val decoder = Charsets.UTF_8.newDecoder()
                .onMalformedInput(CodingErrorAction.REPORT)
                .onUnmappableCharacter(CodingErrorAction.REPORT)
            decoder.decode(ByteBuffer.wrap(bytes)).toString()
        } catch (_: CharacterCodingException) {
            try {
                String(bytes, Charset.forName("GBK"))
            } catch (_: Exception) {
                String(bytes, Charsets.UTF_8)
            }
        }
    }

    /** 读取文件开头最多 maxBytes 字节（内嵌歌词解析用） */
    private fun readHead(uri: Uri, maxBytes: Int): ByteArray? {
        return try {
            val afd = contentResolver.openAssetFileDescriptor(uri, "r") ?: return null
            afd.use { d ->
                FileInputStream(d.fileDescriptor).use { input ->
                    val buf = ByteArray(maxBytes)
                    var off = 0
                    while (off < maxBytes) {
                        val n = input.read(buf, off, maxBytes - off)
                        if (n < 0) break
                        off += n
                    }
                    buf.copyOf(off)
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    /** 读取文件末尾最多 tailBytes 字节（ID3v1 歌词解析用） */
    private fun readTail(uri: Uri, tailBytes: Int): ByteArray? {
        return try {
            val afd = contentResolver.openAssetFileDescriptor(uri, "r") ?: return null
            afd.use { d ->
                val length = d.length
                if (length <= 0) return null
                val start = maxOf(0, length - tailBytes)
                FileInputStream(d.fileDescriptor).use { input ->
                    input.skip(start)
                    val buf = ByteArray((length - start).toInt())
                    var off = 0
                    while (off < buf.size) {
                        val n = input.read(buf, off, buf.size - off)
                        if (n < 0) break
                        off += n
                    }
                    buf.copyOf(off)
                }
            }
        } catch (_: Exception) {
            null
        }
    }

    /** 同目录封面文件兜底：常见 cover/folder/album/front/封面 文件名（jpg/png） */
    private fun findFolderCover(dir: DocumentFile): ByteArray? {
        return try {
            val cover = dir.listFiles().firstOrNull { f ->
                f.isFile && f.name?.lowercase() in coverNames
            } ?: return null
            val stream = contentResolver.openInputStream(cover.uri) ?: return null
            stream.use { s ->
                val bytes = s.readBytes()
                if (bytes.size > MAX_COVER_BYTES) null else bytes
            }
        } catch (_: Exception) {
            null
        }
    }

    /**
     * 尽力提取内嵌歌词：
     * - MP3：ID3v2 USLT/ULT 帧 + ID3v1 LYRICS 兜底
     * - FLAC：Vorbis Comment 的 LYRICS 字段
     * 其余格式暂不支持；任何失败都返回 null。
     */
    private fun extractEmbeddedLyrics(uri: Uri, fileName: String): String? {
        return try {
            val lower = fileName.lowercase()
            when {
                lower.endsWith(".mp3") ->
                    readHead(uri, 512 * 1024)?.let { extractId3v2Lyrics(it) }
                        ?: readTail(uri, 128)?.let { extractId3v1Lyrics(it) }

                lower.endsWith(".flac") ->
                    readHead(uri, 1024 * 1024)?.let { extractFlacLyrics(it) }

                else -> null
            }
        } catch (_: Exception) {
            null
        }
    }

    private fun extractId3v2Lyrics(data: ByteArray): String? {
        if (data.size < 10) return null
        if (data[0] != 'I'.code.toByte() ||
            data[1] != 'D'.code.toByte() ||
            data[2] != '3'.code.toByte()
        ) {
            return null
        }
        val ver = data[3].toInt() and 0xFF
        if (ver < 2 || ver > 4) return null
        val tagSize = readSynchsafe(data, 6)
        if (tagSize <= 0 || 10 + tagSize > data.size) return null

        val idLen = if (ver == 2) 3 else 4
        val sizeLen = if (ver == 2) 3 else 4
        val hasFlags = ver >= 3
        var pos = 10
        val tagEnd = 10 + tagSize
        while (pos + idLen + sizeLen + (if (hasFlags) 2 else 0) <= tagEnd) {
            val id = String(data, pos, idLen, Charsets.ISO_8859_1)
            if (id.all { it == '\u0000' }) break
            val sizeOff = pos + idLen
            val frameSize = when {
                ver == 2 -> readIntBE(data, sizeOff, 3)
                ver == 4 -> readSynchsafe(data, sizeOff)
                else -> readIntBE(data, sizeOff, 4)
            }
            if (frameSize <= 0) break
            val frameStart = sizeOff + sizeLen + (if (hasFlags) 2 else 0)
            val frameEnd = frameStart + frameSize
            if (frameEnd > tagEnd) break
            if (id == "USLT" || id == "ULT") {
                val text = parseId3LyricsFrame(data, frameStart, frameEnd)
                if (!text.isNullOrBlank()) return text
            }
            pos = frameEnd
        }
        return null
    }

    private fun parseId3LyricsFrame(data: ByteArray, start: Int, end: Int): String? {
        if (end - start < 4) return null
        val enc = data[start].toInt() and 0xFF
        var p = start + 1 + 3 // 编码字节 + 语言 3 字节
        if (p >= end) return null
        // 跳过内容描述符：单字节编码以 00 结尾，UTF-16 以 00 00 结尾
        while (p < end) {
            if (data[p] == 0.toByte()) {
                if ((enc == 1 || enc == 2) && p + 1 < end && data[p + 1] == 0.toByte()) {
                    p += 2
                } else {
                    p += 1
                }
                break
            }
            p++
        }
        if (p >= end) return null
        val textBytes = data.copyOfRange(p, end)
        return when (enc) {
            0 -> String(textBytes, Charsets.ISO_8859_1)
            1 -> decodeUtf16(textBytes)
            2 -> String(textBytes, Charsets.UTF_16BE)
            else -> String(textBytes, Charsets.UTF_8)
        }.ifBlank { null }
    }

    private fun decodeUtf16(bytes: ByteArray): String {
        return when {
            bytes.size >= 2 && bytes[0] == 0xFF.toByte() && bytes[1] == 0xFE.toByte() ->
                String(bytes, 2, bytes.size - 2, Charsets.UTF_16LE)

            bytes.size >= 2 && bytes[0] == 0xFE.toByte() && bytes[1] == 0xFF.toByte() ->
                String(bytes, 2, bytes.size - 2, Charsets.UTF_16BE)

            else -> String(bytes, Charsets.UTF_16LE)
        }
    }

    private fun extractId3v1Lyrics(tail: ByteArray): String? {
        if (tail.size < 128) return null
        val start = tail.size - 128
        if (tail[start] != 'T'.code.toByte() ||
            tail[start + 1] != 'A'.code.toByte() ||
            tail[start + 2] != 'G'.code.toByte()
        ) {
            return null
        }
        val lyrics = String(tail, start + 125, 60, Charsets.ISO_8859_1)
            .trim { it == ' ' || it == '\u0000' }
        return lyrics.ifBlank { null }
    }

    private fun extractFlacLyrics(data: ByteArray): String? {
        if (data.size < 8) return null
        if (String(data, 0, 4, Charsets.ISO_8859_1) != "fLaC") return null
        var pos = 4
        var last = false
        while (!last && pos + 4 <= data.size) {
            val header = data[pos].toInt() and 0xFF
            last = (header and 0x80) != 0
            val type = header and 0x7F
            val len = readIntBE(data, pos + 1, 3)
            val bodyStart = pos + 4
            val bodyEnd = bodyStart + len
            if (bodyEnd > data.size) return null
            if (type == 4) return parseVorbisLyrics(data, bodyStart, bodyEnd)
            pos = bodyEnd
        }
        return null
    }

    private fun parseVorbisLyrics(data: ByteArray, start: Int, end: Int): String? {
        var p = start
        if (p + 4 > end) return null
        val vendorLen = readIntLE(data, p)
        p += 4 + vendorLen
        if (p + 4 > end) return null
        val count = readIntLE(data, p)
        p += 4
        var lyrics: String? = null
        for (i in 0 until count) {
            if (p + 4 > end) break
            val len = readIntLE(data, p)
            p += 4
            if (p + len > end) break
            val valueStart = p
            val eq = indexOfByte(data, valueStart, p + len, '='.code.toByte())
            if (eq > valueStart) {
                val key = String(
                    data, valueStart, eq - valueStart, Charsets.ISO_8859_1
                )
                if (key.equals("LYRICS", ignoreCase = true)) {
                    lyrics = String(
                        data, eq + 1, p + len - eq - 1, Charsets.UTF_8
                    )
                }
            }
            p += len
        }
        return lyrics?.ifBlank { null }
    }

    private fun indexOfByte(data: ByteArray, from: Int, to: Int, target: Byte): Int {
        for (i in from until to) {
            if (data[i] == target) return i
        }
        return -1
    }

    private fun readSynchsafe(data: ByteArray, off: Int): Int =
        ((data[off].toInt() and 0x7F) shl 21) or
            ((data[off + 1].toInt() and 0x7F) shl 14) or
            ((data[off + 2].toInt() and 0x7F) shl 7) or
            (data[off + 3].toInt() and 0x7F)

    private fun readIntBE(data: ByteArray, off: Int, len: Int): Int {
        var v = 0
        for (i in 0 until len) v = (v shl 8) or (data[off + i].toInt() and 0xFF)
        return v
    }

    private fun readIntLE(data: ByteArray, off: Int): Int =
        (data[off].toInt() and 0xFF) or
            ((data[off + 1].toInt() and 0xFF) shl 8) or
            ((data[off + 2].toInt() and 0xFF) shl 16) or
            ((data[off + 3].toInt() and 0xFF) shl 24)

    companion object {
        private const val REQ_PICK_FOLDER = 1001
        private const val MAX_DEPTH = 6
        private const val MAX_TEXT_BYTES = 512 * 1024
        private const val MAX_COVER_BYTES = 5 * 1024 * 1024
    }
}
