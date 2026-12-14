package com.qinghan.clean_dictionary

import android.Manifest
import android.app.Activity
import android.content.ContentUris
import android.content.Intent
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.net.Uri
import android.os.Build
import android.provider.MediaStore
import android.provider.OpenableColumns
import android.provider.Settings
import android.util.Size
import androidx.core.content.FileProvider
import java.io.ByteArrayOutputStream
import android.media.AudioAttributes
import android.media.MediaPlayer
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.speech.tts.Voice
import java.util.Locale
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.File
import java.io.InputStreamReader

/// Lexisle 平台通道：系统分享、文本文件选择/保存、本机 TTS、
/// 随包真人录音播放（原生 MediaPlayer，零新依赖、零新权限）。
/// 语音识别已隐藏：无法确认本机离线识别，不派发系统识别 Intent。
/// 全部走 Android 原生 Intent，不引入第三方插件。
class MainActivity : FlutterActivity() {
    private var tts: TextToSpeech? = null
    private var player: MediaPlayer? = null
    private var channel: MethodChannel? = null
    private var ttsReady = false

    /// TTS 请求序号（Dart 未传 utteranceId 时原生自增生成；
    /// stopAudio 时也递增，使旧回调失效）。
    private var utteranceSeq = 0

    /// 当前 TTS 请求的 utteranceId；异步回调只转发当前 id 的，
    /// 旧 id（被新音顶掉/已 stop）丢弃并计数。
    private var currentUtteranceId: String? = null
    private var droppedStaleTtsCallbacks = 0
    private var pendingResult: MethodChannel.Result? = null
    private var pendingSaveContent: String? = null
    private var pendingCaptureFile: File? = null
    private var pendingPermResult: MethodChannel.Result? = null

    companion object {
        private const val REQ_PICK = 4101
        private const val REQ_SAVE = 4102
        private const val REQ_PICK_IMAGE = 4104
        private const val REQ_CAPTURE = 4105
        private const val REQ_PICK_DOC = 4106
        private const val REQ_MEDIA_PERM = 4107
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "lexisle/platform")
        channel?.setMethodCallHandler { call, result ->
            // 原生异常绝不崩进程：任何分支抛错都回 error，
            // Dart 侧已对各方法做失败提示/降级（详情点击退出防御）。
            try {
                when (call.method) {
                    "shareText" -> {
                        val text = call.argument<String>("text") ?: ""
                        val intent = Intent(Intent.ACTION_SEND).apply {
                            type = "text/plain"
                            putExtra(Intent.EXTRA_TEXT, text)
                        }
                        try {
                            startActivity(Intent.createChooser(intent, null))
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("share_failed", e.message, null)
                        }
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
                    "speak" -> {
                        // 本机 TTS 发音：只用离线音色，en-GB / en-US
                        // 必须各自有对应音色才发声；缺失时回报
                        // "missing"，绝不用同一音色冒充两种口音，
                        // 也不用需联网的音色（本应用无 INTERNET 权限）。
                        val text = call.argument<String>("text") ?: ""
                        val localeTag = call.argument<String>("locale") ?: "en-US"
                        val utteranceId = call.argument<String>("utteranceId")
                        speak(text, Locale.forLanguageTag(localeTag), utteranceId) { status ->
                            result.success(status)
                        }
                    }
                    "ttsVoices" -> {
                        // 回报引擎全部音色（名称/语言标签/是否需联网），
                        // Dart 侧据此判定 en-GB/en-US 离线音色是否可用。
                        ttsVoices { voices -> result.success(voices) }
                    }
                    "playAsset" -> {
                        // 播放随包真人录音资产（assets/audio/...）。
                        val asset = call.argument<String>("asset") ?: ""
                        val volume = call.argument<Double>("volume") ?: 1.0
                        result.success(playAsset(asset, volume.toFloat()))
                    }
                    "stopAudio" -> {
                        stopPlayer()
                        // 递增序号并清当前 id：stop 前请求的迟到
                        // onError/onDone 回调一律丢弃，不覆盖新音。
                        utteranceSeq++
                        currentUtteranceId = null
                        tts?.stop()
                        result.success(null)
                    }

                    "mediaPermission" -> {
                        // 相册权限状态：granted / limited（部分照片）/ denied。
                        result.success(mediaPermissionState())
                    }
                    "requestMediaPermission" -> {
                        if (mediaPermissionState() == "granted") {
                            result.success("granted")
                        } else {
                            pendingPermResult = result
                            val perms = if (Build.VERSION.SDK_INT >= 34) {
                                arrayOf(
                                    Manifest.permission.READ_MEDIA_IMAGES,
                                    Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED,
                                )
                            } else if (Build.VERSION.SDK_INT >= 33) {
                                arrayOf(Manifest.permission.READ_MEDIA_IMAGES)
                            } else {
                                arrayOf(Manifest.permission.READ_EXTERNAL_STORAGE)
                            }
                            requestPermissions(perms, REQ_MEDIA_PERM)
                        }
                    }
                    "listAlbums" -> {
                        Thread {
                            val albums = try { listAlbums() } catch (e: Exception) { emptyList() }
                            runOnUiThread { result.success(albums) }
                        }.start()
                    }
                    "listImages" -> {
                        val albumId = call.argument<String>("albumId")
                        val offset = call.argument<Int>("offset") ?: 0
                        val limit = (call.argument<Int>("limit") ?: 60).coerceIn(1, 200)
                        Thread {
                            val images = try {
                                listImages(albumId, offset, limit)
                            } catch (e: Exception) {
                                emptyList()
                            }
                            runOnUiThread { result.success(images) }
                        }.start()
                    }
                    "imageThumbnail" -> {
                        val uri = call.argument<String>("uri") ?: ""
                        val size = (call.argument<Int>("size") ?: 256).coerceIn(64, 1024)
                        Thread {
                            val bytes = try { imageThumbnail(uri, size) } catch (e: Exception) { null }
                            runOnUiThread { result.success(bytes) }
                        }.start()
                    }
                    "copyImageToCache" -> {
                        val uri = call.argument<String>("uri") ?: ""
                        Thread {
                            val path = try {
                                copyUriToAttachments(Uri.parse(uri), "image")
                            } catch (e: Exception) {
                                null
                            }
                            runOnUiThread { result.success(path) }
                        }.start()
                    }
                    "capturePhoto" -> {
                        pendingResult = result
                        val dir = File(cacheDir, "attachments").apply { mkdirs() }
                        val file = File(dir, "capture_${System.currentTimeMillis()}.jpg")
                        pendingCaptureFile = file
                        val uri = FileProvider.getUriForFile(
                            this, "$packageName.fileprovider", file,
                        )
                        val intent = Intent(MediaStore.ACTION_IMAGE_CAPTURE).apply {
                            putExtra(MediaStore.EXTRA_OUTPUT, uri)
                            addFlags(Intent.FLAG_GRANT_WRITE_URI_PERMISSION)
                        }
                        try {
                            startActivityForResult(intent, REQ_CAPTURE)
                        } catch (e: Exception) {
                            pendingResult = null
                            result.error("camera_unavailable", e.message, null)
                        }
                    }
                    "pickDocument" -> {
                        pendingResult = result
                        val intent = Intent(Intent.ACTION_OPEN_DOCUMENT).apply {
                            addCategory(Intent.CATEGORY_OPENABLE)
                            type = "*/*"
                        }
                        startActivityForResult(intent, REQ_PICK_DOC)
                    }
                    "openAppSettings" -> {
                        try {
                            startActivity(
                                Intent(
                                    Settings.ACTION_APPLICATION_DETAILS_SETTINGS,
                                    Uri.parse("package:$packageName"),
                                ),
                            )
                            result.success(true)
                        } catch (e: Exception) {
                            result.success(false)
                        }
                    }
                    "secretDelete" -> {
                        val key = call.argument<String>("key") ?: ""
                        result.success(secretDelete(key))
                    }
                    else -> result.notImplemented()
                }
            } catch (e: Exception) {
                try {
                    result.error("native_error", e.message, null)
                } catch (_: Exception) {
                    // result 已回复过则忽略。
                }
            }
            }
    }

    /// 确保 TTS 引擎已初始化，回调是否可用。
    private fun ensureTts(callback: (Boolean) -> Unit) {
        val engine = tts
        if (engine == null) {
            try {
                tts = TextToSpeech(this) { status ->
                    ttsReady = status == TextToSpeech.SUCCESS
                    if (ttsReady) tts?.setOnUtteranceProgressListener(ttsListener)
                    callback(ttsReady)
                }
            } catch (e: Exception) {
                tts = null
                ttsReady = false
                callback(false)
            }
        } else {
            callback(ttsReady)
        }
    }

    /// 异步播放进度：onError/onDone 只转发当前 utterance 的，
    /// 旧请求迟到回调丢弃（计数），不覆盖当前新音状态。
    private val ttsListener = object : UtteranceProgressListener() {
        override fun onStart(utteranceId: String?) {}

        override fun onDone(utteranceId: String?) {
            forwardTtsCallback("ttsDone", utteranceId, null)
        }

        @Deprecated("Deprecated in Java")
        override fun onError(utteranceId: String?) {
            forwardTtsCallback("ttsError", utteranceId, TextToSpeech.ERROR)
        }

        override fun onError(utteranceId: String?, errorCode: Int) {
            forwardTtsCallback("ttsError", utteranceId, errorCode)
        }
    }

    private fun forwardTtsCallback(method: String, utteranceId: String?, code: Int?) {
        if (!isCurrentUtterance(utteranceId, currentUtteranceId)) {
            droppedStaleTtsCallbacks++
            return
        }
        val args = if (code == null) {
            mapOf<String, Any>("utteranceId" to utteranceId!!)
        } else {
            mapOf<String, Any>("utteranceId" to utteranceId!!, "code" to code)
        }
        // MethodChannel 须在平台（主）线程调用。
        runOnUiThread { channel?.invokeMethod(method, args) }
    }

    private fun speak(
        text: String,
        locale: Locale,
        utteranceId: String?,
        callback: (String) -> Unit,
    ) {
        ensureTts { ready ->
            if (!ready) {
                callback("unavailable")
            } else {
                callback(speakNow(text, locale, utteranceId))
            }
        }
    }

    /// 选离线音色发声。返回状态字符串：
    /// "ok" / "missing"（无对应已安装离线音色，不发声、
    /// 不跳系统下载）/ "voice_error"（setVoice 失败）/
    /// "speak_error"（speak 返回 ERROR）/ "unavailable"。
    /// 选音色三重过滤（调 setVoice 前排除）：未安装音色
    /// （features 含 KEY_FEATURE_NOT_INSTALLED）、需联网音色、
    /// locale 语言+地区不精确者（en-GB 不能用 en-US/en-AU）。
    private fun speakNow(text: String, locale: Locale, utteranceId: String?): String {
        // TTS 发声前停掉真人录音，避免叠音。
        stopPlayer()
        val engine = tts ?: return "unavailable"
        val voice = try {
            engine.voices?.firstOrNull { v -> isUsableOfflineVoice(v, locale) }
        } catch (e: Exception) {
            return "unavailable"
        } ?: return "missing"
        // setVoice 失败绝不硬播（可能仍是上一个口音的音色）。
        val voiceRc = try {
            engine.setVoice(voice)
        } catch (e: Exception) {
            TextToSpeech.ERROR
        }
        if (voiceRc != TextToSpeech.SUCCESS) {
            currentUtteranceId = null
            return "voice_error"
        }
        try {
            engine.setSpeechRate(0.9f)
            engine.setOnUtteranceProgressListener(ttsListener)
        } catch (e: Exception) {
            currentUtteranceId = null
            return "unavailable"
        }
        val id = utteranceId?.takeIf { it.isNotEmpty() }
            ?: "lexisle-tts-${++utteranceSeq}"
        currentUtteranceId = id
        val rc = try {
            engine.speak(text, TextToSpeech.QUEUE_FLUSH, null, id)
        } catch (e: Exception) {
            TextToSpeech.ERROR
        }
        if (rc == TextToSpeech.ERROR) {
            currentUtteranceId = null
            return "speak_error"
        }
        return "ok"
    }

    /// 回报引擎全部音色及标记（name/locale/network/notInstalled），
    /// Dart 侧据此判定可用性：未安装、需联网、locale 不精确者
    /// 都不算可用（与播放选音色同一套三重过滤）。只回报、
    /// 不触发任何下载 Intent（绝不发 ACTION_INSTALL_TTS_DATA）。
    private fun ttsVoices(callback: (List<Map<String, Any>>) -> Unit) {
        ensureTts { ready ->
            val engine = tts
            if (!ready || engine == null) {
                callback(emptyList())
                return@ensureTts
            }
            val voices = try {
                engine.voices.orEmpty().map { v ->
                    mapOf<String, Any>(
                        "name" to v.name,
                        "locale" to v.locale.toLanguageTag(),
                        "network" to v.isNetworkConnectionRequired,
                        "notInstalled" to isVoiceNotInstalled(v.features),
                    )
                }
            } catch (e: Exception) {
                emptyList()
            }
            callback(voices)
        }
    }

    /// 播放 Flutter 资产里的真人录音。单播放器：新播放先释放旧的
    /// （切词停旧、连点重播不叠音）；不提前 stop，播完由
    /// onCompletion 释放并回调 Dart 清理标记，尾音不截断。
    /// 返回 "ok" / "error"（Dart 侧 error 时退 TTS 并标明）。
    private fun playAsset(asset: String, volume: Float = 1.0f): String {
        if (asset.isEmpty()) return "error"
        tts?.stop()
        stopPlayer()
        return try {
            val mp = MediaPlayer()
            mp.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_MEDIA)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SPEECH)
                    .build(),
            )
            val path = "flutter_assets/$asset"
            try {
                // 优先 AssetManager fd 直读（Flutter 资产通常未压缩）。
                assets.openFd(path).use { afd ->
                    mp.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
                }
            } catch (e: Exception) {
                // 资产被压缩时 openFd 不可用：复制到缓存文件再播。
                val cache = File(cacheDir, "human_audio_" + File(asset).name)
                assets.open(path).use { input ->
                    cache.outputStream().use { output -> input.copyTo(output) }
                }
                mp.setDataSource(cache.absolutePath)
            }
            mp.setOnCompletionListener {
                if (player === it) player = null
                it.release()
                // 带资产路径：Dart 侧据此忽略迟到的旧完成回调，
                // 不清新播放标记。
                channel?.invokeMethod("audioCompleted", asset)
            }
            mp.setOnErrorListener { p, _, _ ->
                if (player === p) player = null
                p.release()
                channel?.invokeMethod("audioCompleted", asset)
                true
            }
            // 播放器侧温和限响（如 apple/more 英音），不改源音。
            val v = volume.coerceIn(0.0f, 1.0f)
            mp.setVolume(v, v)
            mp.prepare()
            player = mp
            mp.start()
            "ok"
        } catch (e: Exception) {
            stopPlayer()
            "error"
        }
    }

    private fun stopPlayer() {
        player?.let {
            try {
                it.stop()
            } catch (e: Exception) {
                // 未 start 的播放器 stop 会抛，忽略后直接释放。
            }
            try {
                it.release()
            } catch (e: Exception) {
            }
        }
        player = null
    }

    override fun onDestroy() {
        stopPlayer()
        tts?.stop()
        tts?.shutdown()
        super.onDestroy()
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
            REQ_CAPTURE -> {
                val file = pendingCaptureFile
                pendingCaptureFile = null
                if (file != null && file.exists() && file.length() > 0) {
                    result.success(file.absolutePath)
                } else {
                    result.success(null)
                }
            }
            REQ_PICK_DOC -> {
                val uri = data.data
                if (uri == null) {
                    result.success(null)
                    return
                }
                try {
                    val name = displayName(uri)
                    val mime = contentResolver.getType(uri) ?: ""
                    val path = copyUriToAttachments(uri, "doc")
                    // 文本类文档直接抽取文本（txt/md/csv/json/log），
                    // 其他格式只回路径与元信息，Dart 侧如实标注。
                    val text = if (isTextDocument(name, mime)) {
                        File(path).readText(Charsets.UTF_8).take(200000)
                    } else {
                        null
                    }
                    result.success(
                        mapOf(
                            "name" to name,
                            "path" to path,
                            "mime" to mime,
                            "text" to text,
                            "size" to File(path).length(),
                        ),
                    )
                } catch (e: Exception) {
                    result.error("doc_failed", e.message, null)
                }
            }
            else -> result.success(null)
        }
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray,
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQ_MEDIA_PERM) {
            val r = pendingPermResult
            pendingPermResult = null
            r?.success(mediaPermissionState())
        }
    }

    private fun mediaPermissionState(): String {
        fun granted(perm: String) =
            checkSelfPermission(perm) == PackageManager.PERMISSION_GRANTED
        return when {
            Build.VERSION.SDK_INT >= 33 &&
                granted(Manifest.permission.READ_MEDIA_IMAGES) -> "granted"
            Build.VERSION.SDK_INT >= 34 &&
                granted(Manifest.permission.READ_MEDIA_VISUAL_USER_SELECTED) -> "limited"
            Build.VERSION.SDK_INT < 33 &&
                granted(Manifest.permission.READ_EXTERNAL_STORAGE) -> "granted"
            else -> "denied"
        }
    }

    /// 相册列表（bucket 聚合计数），最近图片由 albumId=null 表示。
    private fun listAlbums(): List<Map<String, Any>> {
        val uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Images.Media.BUCKET_ID,
            MediaStore.Images.Media.BUCKET_DISPLAY_NAME,
        )
        val counts = linkedMapOf<String, Pair<String, Int>>()
        contentResolver.query(uri, projection, null, null, null)?.use { c ->
            val idIdx = c.getColumnIndexOrThrow(MediaStore.Images.Media.BUCKET_ID)
            val nameIdx =
                c.getColumnIndexOrThrow(MediaStore.Images.Media.BUCKET_DISPLAY_NAME)
            while (c.moveToNext()) {
                val id = c.getString(idIdx) ?: continue
                val name = c.getString(nameIdx) ?: "相册"
                val prev = counts[id]
                counts[id] = name to ((prev?.second ?: 0) + 1)
            }
        }
        return counts.entries
            .sortedByDescending { it.value.second }
            .map { mapOf("id" to it.key, "name" to it.value.first, "count" to it.value.second) }
    }

    /// 分页列图片（大相册不一次全载）：按添加时间倒序。
    private fun listImages(
        albumId: String?,
        offset: Int,
        limit: Int,
    ): List<Map<String, Any>> {
        val uri = MediaStore.Images.Media.EXTERNAL_CONTENT_URI
        val projection = arrayOf(
            MediaStore.Images.Media._ID,
            MediaStore.Images.Media.DISPLAY_NAME,
            MediaStore.Images.Media.DATE_ADDED,
            MediaStore.Images.Media.WIDTH,
            MediaStore.Images.Media.HEIGHT,
        )
        val selection = if (albumId.isNullOrEmpty()) null
            else "${MediaStore.Images.Media.BUCKET_ID} = ?"
        val args = if (albumId.isNullOrEmpty()) null else arrayOf(albumId)
        val sort = "${MediaStore.Images.Media.DATE_ADDED} DESC"
        val out = mutableListOf<Map<String, Any>>()
        contentResolver.query(uri, projection, selection, args, sort)?.use { c ->
            if (offset > 0 && !c.move(offset)) return out
            val idIdx = c.getColumnIndexOrThrow(MediaStore.Images.Media._ID)
            val nameIdx = c.getColumnIndexOrThrow(MediaStore.Images.Media.DISPLAY_NAME)
            val wIdx = c.getColumnIndex(MediaStore.Images.Media.WIDTH)
            val hIdx = c.getColumnIndex(MediaStore.Images.Media.HEIGHT)
            var n = 0
            while (n < limit && c.moveToNext()) {
                val id = c.getLong(idIdx)
                out.add(
                    mapOf(
                        "uri" to ContentUris.withAppendedId(uri, id).toString(),
                        "name" to (c.getString(nameIdx) ?: ""),
                        "width" to if (wIdx >= 0) c.getInt(wIdx) else 0,
                        "height" to if (hIdx >= 0) c.getInt(hIdx) else 0,
                    ),
                )
                n++
            }
        }
        return out
    }

    /// 系统缩略图（loadThumbnail，API 29+；minSdk 26 时回退解码缩放）。
    private fun imageThumbnail(uriStr: String, size: Int): ByteArray? {
        val uri = Uri.parse(uriStr)
        val bmp: Bitmap? = if (Build.VERSION.SDK_INT >= 29) {
            try {
                contentResolver.loadThumbnail(uri, Size(size, size), null)
            } catch (e: Exception) {
                null
            }
        } else {
            null
        }
        val bitmap = bmp ?: run {
            val opts = android.graphics.BitmapFactory.Options().apply {
                inSampleSize = 4
            }
            contentResolver.openInputStream(uri)?.use {
                android.graphics.BitmapFactory.decodeStream(it, null, opts)
            }
        } ?: return null
        val out = ByteArrayOutputStream()
        bitmap.compress(Bitmap.CompressFormat.JPEG, 80, out)
        return out.toByteArray()
    }

    private fun copyUriToAttachments(uri: Uri, prefix: String): String {
        val dir = File(cacheDir, "attachments").apply { mkdirs() }
        val name = displayName(uri).ifEmpty { "$prefix-${System.currentTimeMillis()}" }
        val safe = name.replace(Regex("[^A-Za-z0-9._-]"), "_")
        val file = File(dir, "${System.currentTimeMillis()}_$safe")
        contentResolver.openInputStream(uri)?.use { input ->
            file.outputStream().use { output -> input.copyTo(output) }
        } ?: throw IllegalStateException("无法读取所选文件")
        return file.absolutePath
    }

    private fun isTextDocument(name: String, mime: String): Boolean {
        val lower = name.lowercase()
        return mime.startsWith("text/") ||
            mime == "application/json" ||
            listOf(".txt", ".md", ".csv", ".json", ".log", ".tsv")
                .any { lower.endsWith(it) }
    }

    // ---- 旧 BYOK 密钥清理：AI 服务已下线，仅保留删除旧密文 ----

    private fun secretDelete(key: String): Boolean {
        getSharedPreferences("lexisle_secrets", MODE_PRIVATE).edit()
            .remove(key).apply()
        return true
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

/// 音色数据未安装：features 含 KEY_FEATURE_NOT_INSTALLED。
/// 纯函数（只吃原始值），可 JVM 单测。
internal fun isVoiceNotInstalled(features: Set<String>?): Boolean =
    features?.contains(TextToSpeech.Engine.KEY_FEATURE_NOT_INSTALLED) == true

/// 三重过滤的纯逻辑：未安装、需联网、语言+地区不精确者排除。
internal fun isUsableOfflineVoice(
    notInstalled: Boolean,
    networkRequired: Boolean,
    voiceLanguage: String,
    voiceCountry: String,
    wantLanguage: String,
    wantCountry: String,
): Boolean =
    !notInstalled &&
        !networkRequired &&
        voiceLanguage == wantLanguage &&
        voiceCountry == wantCountry

private fun isUsableOfflineVoice(voice: Voice, locale: Locale): Boolean =
    isUsableOfflineVoice(
        notInstalled = isVoiceNotInstalled(voice.features),
        networkRequired = voice.isNetworkConnectionRequired,
        voiceLanguage = voice.locale.language,
        voiceCountry = voice.locale.country,
        wantLanguage = locale.language,
        wantCountry = locale.country,
    )

/// 异步回调是否属于当前请求（旧 id / 已 stop 一律 false）。
internal fun isCurrentUtterance(callbackId: String?, currentId: String?): Boolean =
    callbackId != null && currentId != null && callbackId == currentId
