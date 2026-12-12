package com.qinghan.clean_dictionary

import android.app.Activity
import android.content.Intent
import android.net.Uri
import android.provider.OpenableColumns
import android.speech.RecognizerIntent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader

/// Lexisle 平台通道：系统分享、文本文件选择/保存、系统语音识别。
/// 全部走 Android 原生 Intent，不引入第三方插件。
class MainActivity : FlutterActivity() {
    private var pendingResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null

    companion object {
        private const val REQ_PICK = 4101
        private const val REQ_SAVE = 4102
        private const val REQ_SPEECH = 4103
        private const val REQ_PICK_IMAGE = 4104
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lexisle/platform")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        startActivity(Intent.createChooser(intent, null))
                        result.success(null)
                    }
                    "pickTextFile" -> {
                        pendingResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                            putExtra(
                                Intent.EXTRA_MIME_TYPES,
                                arrayOf("text/plain", "text/csv", "application/json"),
                            )
                        }
                        startActivityForResult(intent, REQ_PICK)
                    }
                    "saveTextFile" -> {
                        pendingResult = result
                        pendingSaveContent = call.argument<String>("content") ?: ""
                        val name = call.argument<String>("name") ?: "lexisle.txt"
                        val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TITLE, name)
                        }
                        startActivityForResult(intent, REQ_SAVE)
                    }
                    "pickImage" -> {
                        pendingResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "image/*"
                        }
                        startActivityForResult(intent, REQ_PICK_IMAGE)
                    }
                    "recognizeSpeech" -> {
                        pendingResult = result
                        val intent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                            putExtra(
                                RecognizerIntent.EXTRA_LANGUAGE_MODEL,
                                RecognizerIntent.LANGUAGE_MODEL_FREE_FORM,
                            )
                            putExtra(RecognizerIntent.EXTRA_LANGUAGE, "en-US")
                            putExtra(RecognizerIntent.EXTRA_PROMPT, "说出要查的单词或句子")
                        }
                        try {
                            startActivityForResult(intent, REQ_SPEECH)
                        } catch (e: Exception) {
                            pendingResult = null
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }
    }

    @Deprecated("Deprecated in Java")
    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        val result = pendingResult ?: return
        pendingResult = null
        if (resultCode != Activity.RESULT_OK || data == null) {
            result.success(null)
            pendingSaveContent = null
            return
        }
        when (requestCode) {
            REQ_PICK -> {
                val uri = data.data
                if (uri == null) {
                    result.success(null)
                    return
                }
                try {
                    val content = contentResolver.openInputStream(uri)?.use { stream ->
                        BufferedReader(InputStreamReader(stream, Charsets.UTF_8)).readText()
                    } ?: ""
                    result.success(mapOf("name" to displayName(uri), "content" to content))
                } catch (e: Exception) {
                    result.error("read_failed", e.message, null)
                }
            }
            REQ_SAVE -> {
                val uri = data.data
                val content = pendingSaveContent ?: ""
                pendingSaveContent = null
                if (uri == null) {
                    result.success(false)
                    return
                }
                try {
                    contentResolver.openOutputStream(uri)?.use { stream ->
                        stream.write(content.toByteArray(Charsets.UTF_8))
                    }
                    result.success(true)
                } catch (e: Exception) {
                    result.error("write_failed", e.message, null)
                }
            }
            REQ_PICK_IMAGE -> {
                val uri = data.data
                if (uri == null) {
                    result.success(null)
                    return
                }
                try {
                    result.success(copyWallpaperToAppDir(uri))
                } catch (e: Exception) {
                    result.error("copy_failed", e.message, null)
                }
            }
            REQ_SPEECH -> {
                val matches = data.getStringArrayListExtra(RecognizerIntent.EXTRA_RESULTS)
                result.success(matches?.firstOrNull())
            }
            else -> result.success(null)
        }
    }

    /// 把选中的壁纸图片复制到应用目录 filesDir/wallpapers/，
    /// 返回绝对路径；扩展名按 MIME 类型推断，未知时用 img。
    private fun copyWallpaperToAppDir(uri: Uri): String {
        val ext = when (contentResolver.getType(uri)) {
            "image/jpeg" -> "jpg"
            "image/png" -> "png"
            "image/webp" -> "webp"
            "image/gif" -> "gif"
            "image/heic" -> "heic"
            "image/heif" -> "heif"
            "image/avif" -> "avif"
            else -> "img"
        }
        val dir = File(filesDir, "wallpapers").apply { mkdirs() }
        val file = File(dir, "wallpaper_${System.currentTimeMillis()}.$ext")
        contentResolver.openInputStream(uri)?.use { input ->
            file.outputStream().use { output -> input.copyTo(output) }
        } ?: throw IllegalStateException("无法读取所选图片")
        return file.absolutePath
    }

    private fun displayName(uri: Uri): String {
        var name = ""
        contentResolver.query(uri, null, null, null, null)?.use { cursor ->
            val index = cursor.getColumnIndex(OpenableColumns.DISPLAY_NAME)
            if (index >= 0 && cursor.moveToFirst()) {
                name = cursor.getString(index) ?: ""
            }
        }
        return name
    }
}
