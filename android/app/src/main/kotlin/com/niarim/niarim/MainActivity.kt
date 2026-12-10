package com.niarim.niarim

import android.app.Activity
import android.app.ActivityManager
import android.Manifest
import android.content.pm.PackageManager
import android.graphics.Bitmap
import android.media.MediaMetadataRetriever
import android.os.Build
import java.io.File
import java.io.FileOutputStream
import android.content.ActivityNotFoundException
import android.content.Intent
import android.net.Uri
import android.os.Bundle
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.os.Handler
import android.os.Looper
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import kotlin.concurrent.thread

/**
 * .niashare受信フロー（仕様書06）： 他アプリ/ファイラーから.niashareファイルをタップして開いた際、
 * IntentのデータURIをMethodChannel経由でFlutter側（ShareIntentService）へ渡す。
 */
class MainActivity : FlutterActivity() {
    private val channelName = "com.niarim.niarim/share_intent"
    private val widgetChannelName = "com.niarim.niarim/home_widget_route"
    private val hwVideoEncoderChannelName = "com.niarim.niarim/hw_video_encoder"
    private val postChannelName = "com.niarim.niarim/post_notification"
    private val videoFrameChannelName = "com.niarim.niarim/video_frame"
    private val textToSpeechChannelName = "com.niarim.niarim/text_to_speech"
    private var textToSpeech: TextToSpeech? = null
    private var textToSpeechReady = false
    private var textToSpeechInitializing = false
    private val textToSpeechReadyCallbacks = mutableListOf<(TextToSpeech?) -> Unit>()
    private val pendingSpeechResults = mutableMapOf<String, MethodChannel.Result>()
    private val pendingSpeechFiles = mutableMapOf<String, File>()
    private var pendingPostNotification: Triple<String, String, Boolean>? = null
    private var methodChannel: MethodChannel? = null
    private var widgetChannel: MethodChannel? = null
    private var pendingUri: String? = null
    // ホーム画面ウィジェットのタップで指定されたアプリ内ルート。
    // Flutter側が起動しきる前にIntentが届くため、いったん保持して
    // getInitialRouteで取りに来てもらう（共有ファイルURIと同じ方式）。
    private var pendingWidgetRoute: String? = null
    private val mainHandler = Handler(Looper.getMainLooper())
    private val irodoriProfileExportRequestCode = 0x4952
    private val irodoriRecordingRequestCode = 4312
    private val irodoriReferenceRecorder = IrodoriReferenceRecorder()
    private var pendingIrodoriRecordingStart: Pair<File, MethodChannel.Result>? = null
    private var pendingIrodoriProfileExportResult: MethodChannel.Result? = null
    private var pendingIrodoriProfileExportSource: File? = null

    /**
     * Model-specific RAM guard. v5-Small has a larger working set than the
     * distilled standard model, so Dart passes its conservative minimums and
     * Android checks them again immediately before native load.
     */
    private fun isIrodoriMemoryReady(
        minimumTotalBytes: Long = 6L * 1024L * 1024L * 1024L,
        minimumAvailableBytes: Long = 2L * 1024L * 1024L * 1024L,
    ): Boolean {
        val manager = getSystemService(ACTIVITY_SERVICE) as? ActivityManager ?: return false
        val memory = ActivityManager.MemoryInfo()
        manager.getMemoryInfo(memory)
        return !manager.isLowRamDevice &&
            memory.totalMem >= minimumTotalBytes &&
            memory.availMem >= minimumAvailableBytes
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        pendingUri = extractUri(intent)
        pendingWidgetRoute = CommunityNotices.tappedRoute(this, intent)
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode != irodoriProfileExportRequestCode) return

        val callback = pendingIrodoriProfileExportResult
        val source = pendingIrodoriProfileExportSource
        pendingIrodoriProfileExportResult = null
        pendingIrodoriProfileExportSource = null
        if (callback == null) return

        val uri = data?.data
        if (resultCode != Activity.RESULT_OK || uri == null) {
            callback.success(null)
            return
        }
        if (source == null || !source.isFile) {
            callback.error(
                "IRODORI_PROFILE_EXPORT_SOURCE_MISSING",
                "The private voice profile is unavailable",
                null,
            )
            return
        }

        thread(name = "irodori-profile-export") {
            try {
                val output = contentResolver.openOutputStream(uri, "w")
                    ?: throw java.io.IOException("Could not open the selected destination")
                val copied = output.use { destination ->
                    source.inputStream().use { input -> input.copyTo(destination) }
                }
                if (copied != source.length()) {
                    throw java.io.IOException("The exported voice profile size does not match the source")
                }
                mainHandler.post {
                    callback.success(
                        mapOf(
                            "fileName" to "niarim_fixed_voice.voice.gguf",
                            "bytes" to copied,
                        )
                    )
                }
            } catch (error: Exception) {
                try { contentResolver.delete(uri, null, null) } catch (_: Exception) {}
                mainHandler.post {
                    callback.error("IRODORI_PROFILE_EXPORT_FAILED", error.message, null)
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, channelName)
        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialUri" -> {
                    result.success(pendingUri)
                    pendingUri = null
                }
                "copyUri" -> {
                    val uriStr = call.argument<String>("uri")
                    val path = call.argument<String>("path")
                    val maxBytes = call.argument<Number>("maxBytes")?.toLong()
                    if (uriStr == null || path == null || maxBytes == null) {
                        result.error("INVALID_ARGS", "uri, path and maxBytes are required", null)
                        return@setMethodCallHandler
                    }
                    thread(name = "shared-file-intake") {
                        try {
                            val copied =
                                SharedFileIntake.copy(
                                    applicationContext,
                                    Uri.parse(uriStr),
                                    File(path),
                                    maxBytes,
                                )
                            mainHandler.post { result.success(copied) }
                        } catch (_: SharedFileIntake.TooLargeException) {
                            mainHandler.post {
                                result.error(
                                    "FILE_TOO_LARGE",
                                    "The shared file is over the limit",
                                    null,
                                )
                            }
                        } catch (error: SharedFileIntake.NoSpaceException) {
                            mainHandler.post {
                                result.error(
                                    "NO_SPACE",
                                    "Not enough free space",
                                    error.missingBytes,
                                )
                            }
                        } catch (_: Exception) {
                            mainHandler.post {
                                result.error(
                                    "READ_FAILED",
                                    "The shared file could not be read",
                                    null,
                                )
                            }
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }

        // MP4書き出し用ハードウェアH.264エンコーダー呼び出し（仕様書13：
        // GPLライセンス・特許ロイヤリティ対応のためFFmpeg/libx264を使わない）。
        // MediaCodec/MediaMuxerの処理はUIスレッドをブロックしないよう
        // 別スレッドで実行し、結果はメインスレッドへ戻してから応答する。
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, hwVideoEncoderChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "encodeMp4" -> {
                        @Suppress("UNCHECKED_CAST")
                        val framePaths = call.argument<List<String>>("framePaths")
                        val fps = call.argument<Int>("fps")
                        val width = call.argument<Int>("width")
                        val height = call.argument<Int>("height")
                        val outputPath = call.argument<String>("outputPath")
                        val audioPath = call.argument<String>("audioPath")
                        val bitsPerPixel =
                            call.argument<Double>("bitsPerPixel")
                                ?: HardwareVideoEncoder.DEFAULT_BITS_PER_PIXEL
                        if (
                            framePaths == null ||
                                fps == null ||
                                width == null ||
                                height == null ||
                                outputPath == null
                        ) {
                            result.error(
                                "INVALID_ARGS",
                                "framePaths/fps/width/height/outputPathが不足しています",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        thread(name = "hw-video-encoder") {
                            try {
                                val audioIncluded =
                                    HardwareVideoEncoder.encode(
                                        framePaths,
                                        fps,
                                        width,
                                        height,
                                        outputPath,
                                        audioPath,
                                        bitsPerPixel,
                                    )
                                mainHandler.post { result.success(audioIncluded) }
                            } catch (e: Exception) {
                                mainHandler.post { result.error("ENCODE_FAILED", e.message, null) }
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }


        // Existing Android system TTS is the compatibility fallback.
        // Irodori-TTS is handled by the separate local-only channel below.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, textToSpeechChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "openVoiceSettings" -> {
                        try {
                            // Release the old engine so the next dialog sees a
                            // newly selected engine or newly installed voice data.
                            textToSpeech?.stop()
                            textToSpeech?.shutdown()
                            textToSpeech = null
                            textToSpeechReady = false
                            // Android has no public constant for the
                            // text-to-speech settings screen; this is the action
                            // the system Settings app registers for it. Devices
                            // without it fall back to the engine's voice-data
                            // installer, then to the Settings app itself.
                            val screens = listOf(
                                Intent("com.android.settings.TTS_SETTINGS"),
                                Intent(TextToSpeech.Engine.ACTION_INSTALL_TTS_DATA),
                                Intent(android.provider.Settings.ACTION_SETTINGS),
                            )
                            val opened = screens.any { intent ->
                                try {
                                    startActivity(intent)
                                    true
                                } catch (missing: ActivityNotFoundException) {
                                    false
                                }
                            }
                            if (!opened) {
                                throw ActivityNotFoundException("No settings screen for text-to-speech")
                            }
                            result.success(true)
                        } catch (error: Exception) {
                            result.error(
                                "TTS_SETTINGS_UNAVAILABLE",
                                error.message ?: "Text-to-speech settings are unavailable",
                                null,
                            )
                        }
                    }
                    "offlineVoices" -> withTextToSpeech { engine ->
                        if (engine == null) {
                            result.error(
                                "TTS_UNAVAILABLE",
                                "Android text-to-speech is unavailable",
                                null,
                            )
                        } else {
                            val voices = engine.voices
                                ?.filter { !it.isNetworkConnectionRequired }
                                ?.sortedWith(compareBy({ it.locale.toLanguageTag() }, { it.name }))
                                ?.map {
                                    mapOf(
                                        "name" to it.name,
                                        "locale" to it.locale.toLanguageTag(),
                                        "quality" to it.quality,
                                    )
                                } ?: emptyList()
                            result.success(voices)
                        }
                    }
                    "synthesizeToFile" -> {
                        val text = call.argument<String>("text")?.trim()
                        val voiceName = call.argument<String>("voiceName")
                        val outputPath = call.argument<String>("outputPath")
                        val rate = (call.argument<Double>("rate") ?: 1.0)
                            .toFloat().coerceIn(0.5f, 2.0f)
                        val pitch = (call.argument<Double>("pitch") ?: 1.0)
                            .toFloat().coerceIn(0.5f, 2.0f)
                        if (text.isNullOrBlank() ||
                            voiceName.isNullOrBlank() ||
                            outputPath.isNullOrBlank()
                        ) {
                            result.error("INVALID_ARGS", "text, voiceName and outputPath are required", null)
                            return@setMethodCallHandler
                        }
                        if (text.length > 3500) {
                            result.error("TEXT_TOO_LONG", "Text exceeds the supported request limit", null)
                            return@setMethodCallHandler
                        }
                        val target = try {
                            File(outputPath).canonicalFile
                        } catch (_: Exception) {
                            result.error("INVALID_PATH", "Invalid output path", null)
                            return@setMethodCallHandler
                        }
                        val cacheRoot = cacheDir.canonicalFile.path + File.separator
                        if (!target.path.startsWith(cacheRoot)) {
                            result.error("INVALID_PATH", "Speech output must stay inside the app cache", null)
                            return@setMethodCallHandler
                        }
                        withTextToSpeech { engine ->
                            if (engine == null) {
                                result.error("TTS_UNAVAILABLE", "Android text-to-speech is unavailable", null)
                                return@withTextToSpeech
                            }
                            val voice = engine.voices?.firstOrNull {
                                it.name == voiceName && !it.isNetworkConnectionRequired
                            }
                            if (voice == null) {
                                result.error("VOICE_UNAVAILABLE", "The selected offline voice is no longer available", null)
                                return@withTextToSpeech
                            }
                            if (pendingSpeechResults.isNotEmpty()) {
                                result.error("TTS_BUSY", "Another speech generation is in progress", null)
                                return@withTextToSpeech
                            }
                            try {
                                target.parentFile?.mkdirs()
                                if (target.exists()) target.delete()
                                engine.voice = voice
                                engine.setSpeechRate(rate)
                                engine.setPitch(pitch)
                                val utteranceId = "niarim_" + System.nanoTime()
                                pendingSpeechResults[utteranceId] = result
                                pendingSpeechFiles[utteranceId] = target
                                val status = engine.synthesizeToFile(
                                    text,
                                    Bundle(),
                                    target,
                                    utteranceId,
                                )
                                if (status != TextToSpeech.SUCCESS) {
                                    pendingSpeechResults.remove(utteranceId)
                                    pendingSpeechFiles.remove(utteranceId)?.delete()
                                    result.error("TTS_QUEUE_FAILED", "The voice engine rejected the request", null)
                                }
                            } catch (error: Exception) {
                                pendingSpeechResults.values.remove(result)
                                result.error("TTS_FAILED", error.message ?: "Speech generation failed", null)
                            }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(
            flutterEngine.dartExecutor.binaryMessenger,
            "com.niarim.niarim/irodori_recording",
        ).setMethodCallHandler { call, result ->
            when (call.method) {
                "start" -> {
                    val rawPath = call.argument<String>("path")
                    val path = try {
                        val root = File(filesDir, "niarim_tts").canonicalFile
                        val candidate = if (rawPath.isNullOrBlank()) null else File(rawPath).canonicalFile
                        if (candidate != null && candidate.path.startsWith(root.path + File.separator)) candidate else null
                    } catch (_: Exception) { null }
                    if (path == null) {
                        result.error("INVALID_RECORDING_PATH", "A private Irodori recording path is required.", null)
                    } else if (pendingIrodoriRecordingStart != null) {
                        result.error("RECORDING_PERMISSION_PENDING", "Microphone permission is already being requested.", null)
                    } else if (checkSelfPermission(Manifest.permission.RECORD_AUDIO) != PackageManager.PERMISSION_GRANTED) {
                        pendingIrodoriRecordingStart = path to result
                        requestPermissions(arrayOf(Manifest.permission.RECORD_AUDIO), irodoriRecordingRequestCode)
                    } else {
                        try {
                            result.success(irodoriReferenceRecorder.start(path))
                        } catch (error: Exception) {
                            result.error("IRODORI_RECORDING_START_FAILED", error.message, null)
                        }
                    }
                }
                "stop" -> thread(name = "irodori-recording-finalize") {
                    try {
                        val recording = irodoriReferenceRecorder.stop()
                        mainHandler.post { result.success(recording) }
                    } catch (error: Exception) {
                        mainHandler.post {
                            result.error("IRODORI_RECORDING_STOP_FAILED", error.message, null)
                        }
                    }
                }
                "cancel" -> {
                    pendingIrodoriRecordingStart?.second?.error(
                        "RECORDING_CANCELLED",
                        "The microphone recording request was cancelled.",
                        null,
                    )
                    pendingIrodoriRecordingStart = null
                    irodoriReferenceRecorder.cancel()
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }

        // Optional local-only Irodori-TTS channel. Existing Android system TTS
        // remains unchanged and is used as a compatibility fallback.
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.niarim.niarim/irodori_tts")
            .setMethodCallHandler { call, result ->
                fun privateTtsFile(rawPath: String?): File? {
                    if (rawPath.isNullOrBlank()) return null
                    return try {
                        val root = File(filesDir, "niarim_tts").canonicalFile
                        val candidate = File(rawPath).canonicalFile
                        if (candidate.path.startsWith(root.path + File.separator)) candidate else null
                    } catch (_: Exception) { null }
                }
                when (call.method) {
                    "deviceMemoryInfo" -> {
                        val manager = getSystemService(ACTIVITY_SERVICE) as? ActivityManager
                        val memory = ActivityManager.MemoryInfo()
                        manager?.getMemoryInfo(memory)
                        result.success(
                            mapOf(
                                "lowRam" to (manager?.isLowRamDevice ?: true),
                                "totalMemoryBytes" to memory.totalMem,
                                "availableMemoryBytes" to memory.availMem,
                            )
                        )
                    }
                    "getStorageDirectory" -> {
                        val directory = File(filesDir, "niarim_tts")
                        if (directory.exists() || directory.mkdirs()) {
                            result.success(directory.absolutePath)
                        } else {
                            result.error("IRODORI_STORAGE_UNAVAILABLE", "Could not create private TTS storage", null)
                        }
                    }
                    "installBundledVoiceProfile" -> thread(name = "irodori-install-profile") {
                        try {
                            val directory = File(filesDir, "niarim_tts")
                            if (!directory.exists() && !directory.mkdirs()) {
                                throw java.io.IOException("Could not create private TTS storage")
                            }
                            fun isValidGguf(file: File): Boolean {
                                if (!file.isFile || file.length() <= 4L) return false
                                return try {
                                    file.inputStream().use { input ->
                                        val magic = ByteArray(4)
                                        var offset = 0
                                        while (offset < magic.size) {
                                            val read = input.read(magic, offset, magic.size - offset)
                                            if (read < 0) break
                                            offset += read
                                        }
                                        offset == 4 && String(magic, Charsets.US_ASCII) == "GGUF"
                                    }
                                } catch (_: Exception) {
                                    false
                                }
                            }

                            val target = File(directory, "niarim_fixed_voice.voice.gguf")
                            if (!isValidGguf(target)) {
                                val temporary = File(directory, "niarim_fixed_voice.voice.gguf.tmp")
                                if (temporary.exists() && !temporary.delete()) {
                                    throw java.io.IOException("Could not clear the temporary voice profile")
                                }
                                assets.open("tts/niarim_fixed_voice.voice.gguf").use { input ->
                                    temporary.outputStream().use { output -> input.copyTo(output) }
                                }
                                if (!isValidGguf(temporary)) {
                                    temporary.delete()
                                    throw java.io.IOException("The bundled fixed voice profile is not a valid GGUF file")
                                }
                                if (target.exists() && !target.delete()) {
                                    temporary.delete()
                                    throw java.io.IOException("Could not replace the invalid fixed voice profile")
                                }
                                if (!temporary.renameTo(target) || !isValidGguf(target)) {
                                    temporary.delete()
                                    throw java.io.IOException("Could not install a valid fixed voice profile")
                                }
                            }
                            mainHandler.post { result.success(target.absolutePath) }
                        } catch (error: java.io.FileNotFoundException) {
                            mainHandler.post {
                                result.error("IRODORI_PROFILE_NOT_BUNDLED", "The private NIARIM voice profile is not included in this build", null)
                            }
                        } catch (error: Exception) {
                            mainHandler.post {
                                result.error("IRODORI_PROFILE_INSTALL_FAILED", error.message, null)
                            }
                        }
                    }
                    "exportVoiceProfile" -> {
                        val debuggable =
                            (applicationInfo.flags and android.content.pm.ApplicationInfo.FLAG_DEBUGGABLE) != 0
                        val voice = privateTtsFile(call.argument<String>("voicePath"))
                        if (!debuggable || voice == null || !voice.isFile || voice.length() <= 4L) {
                            result.error("IRODORI_PROFILE_EXPORT_UNAVAILABLE", "A generated private voice profile is required in a debug build", null)
                            return@setMethodCallHandler
                        }
                        val header = ByteArray(4)
                        var count = 0
                        voice.inputStream().use { input ->
                            while (count < header.size) {
                                val read = input.read(header, count, header.size - count)
                                if (read < 0) break
                                count += read
                            }
                        }
                        if (count != 4 || String(header, Charsets.US_ASCII) != "GGUF") {
                            result.error("IRODORI_PROFILE_INVALID", "The fixed voice profile is not a GGUF file", null)
                            return@setMethodCallHandler
                        }
                        if (pendingIrodoriProfileExportResult != null) {
                            result.error("IRODORI_EXPORT_BUSY", "Another voice profile export is already open", null)
                            return@setMethodCallHandler
                        }
                        pendingIrodoriProfileExportResult = result
                        pendingIrodoriProfileExportSource = voice
                        try {
                            val intent = Intent(Intent.ACTION_CREATE_DOCUMENT).apply {
                                addCategory(Intent.CATEGORY_OPENABLE)
                                type = "application/octet-stream"
                                putExtra(Intent.EXTRA_TITLE, "niarim_fixed_voice.voice.gguf")
                            }
                            startActivityForResult(intent, irodoriProfileExportRequestCode)
                        } catch (error: Exception) {
                            pendingIrodoriProfileExportResult = null
                            pendingIrodoriProfileExportSource = null
                            result.error("IRODORI_PROFILE_EXPORT_FAILED", error.message, null)
                        }
                    }
                    "runtimeInfo" -> thread(name = "irodori-runtime-info") {
                        try {
                            val info = IrodoriTtsNative.nativeRuntimeInfo()
                            mainHandler.post { result.success(info) }
                        } catch (error: Throwable) {
                            mainHandler.post { result.error("IRODORI_NATIVE_UNAVAILABLE", error.message, null) }
                        }
                    }
                    "modelInfo" -> {
                        val model = privateTtsFile(call.argument<String>("modelPath"))
                        if (model == null || !model.isFile) {
                            result.error("IRODORI_MODEL_MISSING", "A downloaded private Irodori model is required for metadata.", null)
                            return@setMethodCallHandler
                        }
                        thread(name = "irodori-model-info") {
                            try {
                                val info = IrodoriTtsNative.nativeModelInfo(model.absolutePath)
                                mainHandler.post {
                                    if (info.trimStart().startsWith("{")) {
                                        result.success(info)
                                    } else {
                                        result.error("IRODORI_MODEL_INFO_FAILED", info, null)
                                    }
                                }
                            } catch (error: Throwable) {
                                mainHandler.post {
                                    result.error("IRODORI_MODEL_INFO_FAILED", error.message, null)
                                }
                            }
                        }
                    }
                    "prepareVoiceProfile" -> {
                        if (!isIrodoriMemoryReady()) {
                            result.error(
                                "IRODORI_MEMORY_UNAVAILABLE",
                                "Voice profile creation requires sufficient available memory.",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        val model = privateTtsFile(call.argument<String>("modelPath"))
                        val referencePaths = call.argument<List<String>>("referenceWavPaths").orEmpty()
                        val references = referencePaths.map { privateTtsFile(it) }
                        val voice = privateTtsFile(call.argument<String>("voicePath"))
                        val threads = call.argument<Int>("threads") ?: 2
                        if (model == null || voice == null ||
                            !model.isFile || referencePaths.isEmpty() || referencePaths.size > 32 ||
                            references.any { it == null || !it.isFile || it.length() <= 44L } ||
                            threads !in 1..16
                        ) {
                            result.error(
                                "INVALID_ARGS",
                                "A private model, 1–32 private reference WAVs and profile output are required",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        val referenceFiles = references.filterNotNull()
                        val referenceValidationError =
                            IrodoriReferenceWavValidator.validate(referenceFiles)
                        if (referenceValidationError != null) {
                            result.error(
                                "INVALID_IRODORI_REFERENCE_AUDIO",
                                referenceValidationError,
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        thread(name = "irodori-voice-profile") {
                            try {
                                voice.parentFile?.mkdirs()
                                val error = IrodoriTtsNative.nativeCreateVoiceProfile(
                                    model.absolutePath,
                                    referenceFiles.map { it.absolutePath }.toTypedArray(),
                                    voice.absolutePath,
                                    threads,
                                )
                                mainHandler.post {
                                    if (error.isEmpty() && voice.isFile && voice.length() > 0L) {
                                        result.success(voice.absolutePath)
                                    } else {
                                        voice.delete()
                                        result.error(
                                            "IRODORI_VOICE_PROFILE_FAILED",
                                            error.ifEmpty { "Profile was not created" },
                                            null,
                                        )
                                    }
                                }
                            } catch (error: Throwable) {
                                voice.delete()
                                mainHandler.post {
                                    result.error("IRODORI_VOICE_PROFILE_FAILED", error.message, null)
                                }
                            }
                        }
                    }
                    "loadModel" -> {
                        val minimumTotalBytes =
                            call.argument<Number>("minimumTotalMemoryBytes")?.toLong()
                                ?: 6L * 1024L * 1024L * 1024L
                        val minimumAvailableBytes =
                            call.argument<Number>("minimumAvailableMemoryBytes")?.toLong()
                                ?: 2L * 1024L * 1024L * 1024L
                        if (minimumTotalBytes < 6L * 1024L * 1024L * 1024L ||
                            minimumAvailableBytes < 2L * 1024L * 1024L * 1024L ||
                            minimumAvailableBytes > minimumTotalBytes ||
                            !isIrodoriMemoryReady(minimumTotalBytes, minimumAvailableBytes)
                        ) {
                            result.error(
                                "IRODORI_MEMORY_UNAVAILABLE",
                                "This device currently has insufficient available memory for the selected local Irodori model. Android system TTS remains available.",
                                null,
                            )
                            return@setMethodCallHandler
                        }
                        val model = privateTtsFile(call.argument<String>("modelPath"))
                        val voice = privateTtsFile(call.argument<String>("voicePath"))
                        val threads = call.argument<Int>("threads") ?: 2
                        if (model == null || voice == null || !model.isFile || !voice.isFile ||
                            model.length() <= 1024L * 1024L || voice.length() <= 0L || threads !in 1..16
                        ) {
                            result.error("IRODORI_FILES_MISSING", "Verified model and fixed voice profile must be installed first", null)
                            return@setMethodCallHandler
                        }
                        thread(name = "irodori-model-load") {
                            try {
                                val error = IrodoriTtsNative.nativeLoadModel(model.absolutePath, voice.absolutePath, threads)
                                mainHandler.post {
                                    if (error.isEmpty()) result.success(true)
                                    else result.error("IRODORI_MODEL_LOAD_FAILED", error, null)
                                }
                            } catch (error: Throwable) {
                                mainHandler.post { result.error("IRODORI_MODEL_LOAD_FAILED", error.message, null) }
                            }
                        }
                    }
                    "synthesizeToFile" -> {
                        val text = call.argument<String>("text")?.trim()
                        val output = privateTtsFile(call.argument<String>("outputPath"))
                        val originalAudioPath = call.argument<String>("originalAudioPath").orEmpty()
                        val originalAudio = if (originalAudioPath.isBlank()) {
                            null
                        } else {
                            privateTtsFile(originalAudioPath)
                        }
                        val options = call.argument<Map<String, Any?>>("options").orEmpty()
                        if (text.isNullOrBlank() || text.length > 3500 || output == null ||
                            options.isEmpty() || options.size > 64 ||
                            (originalAudioPath.isNotBlank() &&
                                (originalAudio == null || !originalAudio.isFile || originalAudio.length() <= 44L))
                        ) {
                            result.error(
                                "INVALID_ARGS",
                                "Text, private output, typed Irodori options and optional private continuation WAV are required",
                                null,
                            )
                            return@setMethodCallHandler
                        }

                        val optionNames = ArrayList<String>(options.size)
                        val optionTypes = ArrayList<Int>(options.size)
                        val optionValues = ArrayList<String>(options.size)
                        var invalidOption: String? = null
                        for ((name, value) in options) {
                            if (name.isBlank() || name.length > 80 ||
                                !name.matches(Regex("[a-z_]+"))
                            ) {
                                invalidOption = name
                                break
                            }
                            val type = when (value) {
                                is String -> 0
                                is Boolean -> 3
                                is Byte, is Short, is Int, is Long -> 1
                                is Float, is Double -> 2
                                else -> -1
                            }
                            if (type < 0) {
                                invalidOption = name
                                break
                            }
                            val encoded = when (value) {
                                is Boolean -> if (value) "true" else "false"
                                else -> value.toString()
                            }
                            if (encoded.length > 4096) {
                                invalidOption = name
                                break
                            }
                            optionNames.add(name)
                            optionTypes.add(type)
                            optionValues.add(encoded)
                        }
                        val originalText = options["original_text"] as? String
                        if (invalidOption != null ||
                            ((originalAudio != null) != !originalText.isNullOrBlank())
                        ) {
                            result.error(
                                "INVALID_ARGS",
                                invalidOption?.let { "Unsupported value type or length for Irodori option: $it" }
                                    ?: "original_audio and its exact original_text transcript must be supplied together",
                                null,
                            )
                            return@setMethodCallHandler
                        }

                        thread(name = "irodori-synthesize") {
                            try {
                                output.parentFile?.mkdirs()
                                output.delete()
                                val error = IrodoriTtsNative.nativeSynthesizeToFile(
                                    text,
                                    output.absolutePath,
                                    originalAudio?.absolutePath.orEmpty(),
                                    optionNames.toTypedArray(),
                                    optionTypes.toIntArray(),
                                    optionValues.toTypedArray(),
                                )
                                mainHandler.post {
                                    if (error.isEmpty() && output.isFile && output.length() > 44L) {
                                        result.success(output.absolutePath)
                                    } else {
                                        output.delete()
                                        result.error(
                                            "IRODORI_SYNTHESIS_FAILED",
                                            error.ifEmpty { "No WAV audio was created" },
                                            null,
                                        )
                                    }
                                }
                            } catch (error: Throwable) {
                                output.delete()
                                mainHandler.post {
                                    result.error("IRODORI_SYNTHESIS_FAILED", error.message, null)
                                }
                            }
                        }
                    }
                    "unloadModel" -> thread(name = "irodori-model-unload") {
                        try {
                            IrodoriTtsNative.nativeUnloadModel()
                            mainHandler.post { result.success(true) }
                        } catch (error: Throwable) {
                            mainHandler.post { result.error("IRODORI_UNLOAD_FAILED", error.message, null) }
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // Publish completion notifications are local and have an explicit,
        // owner-only work-detail PendingIntent (works even on cold launch).
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, postChannelName)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "showSuccess" -> {
                        val videoId = call.argument<String>("workId")
                        val owner = call.argument<String>("owner")
                        val scheduled = call.argument<Boolean>("scheduled") ?: false
                        if (videoId == null || !Regex("^[A-Za-z0-9_-]{11}$").matches(videoId)) {
                            result.error("BAD_WORK_ID", "Invalid work ID", null)
                        } else {
                            if (owner != null) showPostNotification(owner, videoId, scheduled)
                            result.success(null)
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "com.niarim.niarim/activity_notice_history")
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "clearOtherAccounts" -> {
                        CommunityNotices.clearOtherAccounts(this, call.argument<String>("owner"))
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, videoFrameChannelName)
            .setMethodCallHandler { call, result ->
                val path = call.argument<String>("path")
                if (path.isNullOrBlank()) {
                    result.error("INVALID_PATH", "動画が指定されていません", null)
                    return@setMethodCallHandler
                }
                when (call.method) {
                    "getVideoDuration", "getVideoSize", "extractFrame" -> thread(name = "thumbnail-frame") {
                        val retriever = MediaMetadataRetriever()
                        try {
                            retriever.setDataSource(path)
                            if (call.method == "getVideoDuration") {
                                val ms = retriever.extractMetadata(
                                    MediaMetadataRetriever.METADATA_KEY_DURATION
                                )?.toLongOrNull() ?: 0L
                                mainHandler.post { result.success(ms.coerceAtMost(Int.MAX_VALUE.toLong()).toInt()) }
                            } else if (call.method == "getVideoSize") {
                                // The size as the video is shown: a phone recording stored
                                // sideways carries a 90/270 degree rotation.
                                fun read(key: Int) = retriever.extractMetadata(key)?.toIntOrNull() ?: 0
                                val width = read(MediaMetadataRetriever.METADATA_KEY_VIDEO_WIDTH)
                                val height = read(MediaMetadataRetriever.METADATA_KEY_VIDEO_HEIGHT)
                                val turned = read(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION) % 180 != 0
                                val size = mapOf(
                                    "width" to (if (turned) height else width),
                                    "height" to (if (turned) width else height),
                                )
                                mainHandler.post { result.success(size) }
                            } else {
                                val ms = call.argument<Int>("timeMs") ?: 0
                                val frame = retriever.getFrameAtTime(
                                    ms.toLong().coerceAtLeast(0) * 1000,
                                    MediaMetadataRetriever.OPTION_CLOSEST_SYNC,
                                ) ?: throw IllegalArgumentException("動画から画像を抽出できません")
                                val scale = minOf(1.0, 1280.0 / maxOf(frame.width, frame.height))
                                val w = maxOf(1, (frame.width * scale).toInt())
                                val h = maxOf(1, (frame.height * scale).toInt())
                                val bitmap = if (scale < 1.0)
                                    Bitmap.createScaledBitmap(frame, w, h, true) else frame
                                val file = File(cacheDir, "niarim_video_frame_${System.nanoTime()}.jpg")
                                FileOutputStream(file).use { output ->
                                    if (!bitmap.compress(Bitmap.CompressFormat.JPEG, 88, output)) {
                                        throw IllegalStateException("サムネイルの生成に失敗しました")
                                    }
                                }
                                if (bitmap !== frame) bitmap.recycle()
                                frame.recycle()
                                mainHandler.post { result.success(file.absolutePath) }
                            }
                        } catch (error: Exception) {
                            mainHandler.post {
                                result.error("FRAME_READ_FAILED", error.message, null)
                            }
                        } finally {
                            retriever.release()
                        }
                    }
                    else -> result.notImplemented()
                }
            }

        // ホーム画面ウィジェットのタップで開くルートをFlutterへ渡す。
        widgetChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, widgetChannelName)
        widgetChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "getInitialRoute" -> {
                    result.success(pendingWidgetRoute)
                    pendingWidgetRoute = null
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        val uri = extractUri(intent)
        if (uri != null) {
            methodChannel?.invokeMethod("onSharedFile", uri)
        }
        val route = CommunityNotices.tappedRoute(this, intent)
        if (route != null) {
            widgetChannel?.invokeMethod("onWidgetRoute", route)
        }
    }

    private fun showPostNotification(
        owner: String, workId: String, scheduled: Boolean
    ) {
        if (!CommunityNotices.publicationEnabled(this)) return
        val record = Triple(owner, workId, scheduled)
        if (Build.VERSION.SDK_INT >= 33 &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) !=
                PackageManager.PERMISSION_GRANTED) {
            pendingPostNotification = record
            requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), 4311)
            return
        }
        postConfirmedNotification(record)
    }

    override fun onRequestPermissionsResult(
        requestCode: Int, permissions: Array<out String>, grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == irodoriRecordingRequestCode) {
            val pending = pendingIrodoriRecordingStart
            pendingIrodoriRecordingStart = null
            if (pending != null) {
                val (path, callback) = pending
                if (grantResults.firstOrNull() == PackageManager.PERMISSION_GRANTED) {
                    try {
                        callback.success(irodoriReferenceRecorder.start(path))
                    } catch (error: Exception) {
                        callback.error("IRODORI_RECORDING_START_FAILED", error.message, null)
                    }
                } else {
                    callback.error("MICROPHONE_PERMISSION_DENIED", "Microphone permission is required to record a voice reference.", null)
                }
            }
            return
        }
        if (requestCode != 4311) return
        val pending = pendingPostNotification
        pendingPostNotification = null
        if (pending != null && grantResults.firstOrNull() ==
            PackageManager.PERMISSION_GRANTED) {
            postConfirmedNotification(pending)
        }
    }

    private fun postConfirmedNotification(item: Triple<String, String, Boolean>) {
        val (owner, workId, scheduled) = item
        thread(name = "post-notification") {
            try {
                CommunityNotices.showPost(applicationContext, owner, workId, scheduled)
            } catch (error: Exception) {
                android.util.Log.w("CommunityNotices", "Post notification unavailable: ${error.javaClass.simpleName}")
            }
        }
    }

    private fun withTextToSpeech(callback: (TextToSpeech?) -> Unit) {
        val ready = textToSpeech
        if (textToSpeechReady && ready != null) {
            callback(ready)
            return
        }
        textToSpeechReadyCallbacks.add(callback)
        if (textToSpeechInitializing) return
        textToSpeechInitializing = true
        try {
            textToSpeech = TextToSpeech(this) { status ->
                mainHandler.post {
                    textToSpeechInitializing = false
                    val engine = textToSpeech
                    if (status == TextToSpeech.SUCCESS && engine != null) {
                        textToSpeechReady = true
                        engine.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                            override fun onStart(utteranceId: String) {}

                            override fun onDone(utteranceId: String) {
                                mainHandler.post {
                                    val pending = pendingSpeechResults.remove(utteranceId)
                                        ?: return@post
                                    val file = pendingSpeechFiles.remove(utteranceId)
                                    if (file != null && file.exists() && file.length() > 44L) {
                                        pending.success(file.absolutePath)
                                    } else {
                                        file?.delete()
                                        pending.error(
                                            "TTS_EMPTY_OUTPUT",
                                            "The voice engine returned an empty audio file",
                                            null,
                                        )
                                    }
                                }
                            }

                            override fun onError(utteranceId: String) {
                                mainHandler.post {
                                    pendingSpeechFiles.remove(utteranceId)?.delete()
                                    pendingSpeechResults.remove(utteranceId)?.error(
                                        "TTS_SYNTHESIS_FAILED",
                                        "The selected voice could not synthesize the text",
                                        null,
                                    )
                                }
                            }
                        })
                    } else {
                        engine?.shutdown()
                        textToSpeech = null
                        textToSpeechReady = false
                    }
                    val callbacks = textToSpeechReadyCallbacks.toList()
                    textToSpeechReadyCallbacks.clear()
                    callbacks.forEach {
                        it(if (textToSpeechReady) textToSpeech else null)
                    }
                }
            }
        } catch (_: Exception) {
            textToSpeechInitializing = false
            textToSpeech = null
            val callbacks = textToSpeechReadyCallbacks.toList()
            textToSpeechReadyCallbacks.clear()
            callbacks.forEach { it(null) }
        }
    }

    override fun onDestroy() {
        pendingIrodoriRecordingStart?.second?.error(
            "ACTIVITY_DESTROYED",
            "The recording request was interrupted.",
            null,
        )
        pendingIrodoriRecordingStart = null
        irodoriReferenceRecorder.cancel()
        pendingSpeechResults.values.forEach {
            it.error("ACTIVITY_DESTROYED", "Speech generation was interrupted", null)
        }
        pendingSpeechResults.clear()
        pendingSpeechFiles.values.forEach { it.delete() }
        pendingSpeechFiles.clear()
        textToSpeech?.stop()
        textToSpeech?.shutdown()
        textToSpeech = null
        thread(name = "irodori-model-release") {
            try { IrodoriTtsNative.nativeUnloadModel() } catch (_: Throwable) {
                // The native library is loaded lazily; no-op when Irodori was never used.
            }
        }
        super.onDestroy()
    }

    private fun extractUri(intent: Intent?): String? {
        if (intent?.action == Intent.ACTION_VIEW) {
            val uri = intent.data ?: return null
            if (uri.scheme == "content" || uri.scheme == "file") return uri.toString()
        }
        return null
    }
}
