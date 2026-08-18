package com.ajax.ajax_music

import android.app.Activity
import android.content.Intent
import android.media.MediaMetadataRetriever
import android.net.Uri
import androidx.documentfile.provider.DocumentFile
import com.ryanheise.audioservice.AudioServiceActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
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
        // 同目录同名 .lrc 边车歌词（claude.md §13.3）
        val baseName = file.name?.substringBeforeLast('.') ?: ""
        val lrc = dir.findFile("$baseName.lrc")
        if (lrc != null && lrc.isFile) map["lrcUri"] = lrc.uri.toString()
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
            map["artwork"] = retriever.embeddedPicture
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
                if (bytes.size > MAX_TEXT_BYTES) null else String(bytes, Charsets.UTF_8)
            }
        } catch (_: Exception) {
            null
        }
    }

    companion object {
        private const val REQ_PICK_FOLDER = 1001
        private const val MAX_DEPTH = 6
        private const val MAX_TEXT_BYTES = 512 * 1024
    }
}
