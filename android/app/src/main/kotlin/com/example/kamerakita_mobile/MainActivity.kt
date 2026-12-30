package com.example.kamerakita_mobile

import androidx.camera.view.PreviewView
import android.view.Surface
import android.view.View
import android.content.Context
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import android.widget.VideoView
import android.widget.MediaController
import android.app.AlertDialog
import android.Manifest
import android.content.pm.PackageManager
import androidx.annotation.NonNull
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import com.example.kamerakita_mobile.camera.CameraManager
import com.example.kamerakita_mobile.camera.OrientationManager
import com.example.kamerakita_mobile.episode.EpisodeManager
import com.example.kamerakita_mobile.security.EncryptionManager
import android.media.AudioAttributes
import android.media.AudioManager
import android.media.MediaPlayer
import android.media.ToneGenerator
import android.os.PowerManager
import android.os.StatFs
import android.speech.tts.TextToSpeech
import android.speech.tts.UtteranceProgressListener
import android.view.WindowManager
import java.util.Locale
import com.example.kamerakita_mobile.security.HashManager
import com.example.kamerakita_mobile.security.KeystoreManager
import com.example.kamerakita_mobile.sensors.SensorRecorder
import com.example.kamerakita_mobile.storage.PrivateCaptureStorage
import java.io.File
import org.json.JSONObject
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.SupervisorJob
import kotlinx.coroutines.cancel
import kotlinx.coroutines.launch
import kotlinx.coroutines.withContext

class MainActivity : FlutterActivity() {
    private val METHOD_CHANNEL = "kamerakita.ai/camera_sensor"
    private val ORIENTATION_CHANNEL = "kamerakita.ai/orientation"
    private val PERCEPTION_CHANNEL = "kamerakita.ai/perception"
    private val activityScope = CoroutineScope(SupervisorJob() + Dispatchers.Main.immediate)

    private var orientationEventSink: EventChannel.EventSink? = null
    private var perceptionEventSink: EventChannel.EventSink? = null
    private var lastReportedHandCount: Int = -1
    private var tts: TextToSpeech? = null
    private var ttsReady: Boolean = false
    private var pendingSpeechText: String? = null
    private var pendingSpeechResult: MethodChannel.Result? = null
    private var countdownPlayer: MediaPlayer? = null
    private lateinit var cameraManager: CameraManager
    private lateinit var sensorRecorder: SensorRecorder
    private lateinit var orientationManager: OrientationManager
    private lateinit var storage: PrivateCaptureStorage
    private lateinit var encryptionManager: EncryptionManager
    private lateinit var episodeManager: EpisodeManager
    private lateinit var handAnalyzer: HandAnalyzer
    
    private var pendingStopResult: MethodChannel.Result? = null
    private var previewView: PreviewView? = null
    private var permissionResult: MethodChannel.Result? = null
    private var recordingActive = false
    private val recordingsDir get() = File(filesDir, "recordings")
    private var lastFinalization: Pair<Map<String, Any>?, String?>? = null
    private var recordingWakeLock: PowerManager.WakeLock? = null

    private fun setKeepScreenOn(enabled: Boolean) {
        runOnUiThread {
            if (isFinishing || isDestroyed) return@runOnUiThread
            if (enabled) {
                window.addFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                previewView?.keepScreenOn = true
            } else {
                window.clearFlags(WindowManager.LayoutParams.FLAG_KEEP_SCREEN_ON)
                previewView?.keepScreenOn = false
            }
        }
    }

    private fun acquireRecordingWakeLock() {
        runCatching {
            val pm = getSystemService(Context.POWER_SERVICE) as PowerManager
            if (recordingWakeLock == null) {
                recordingWakeLock = pm.newWakeLock(
                    PowerManager.PARTIAL_WAKE_LOCK,
                    "kamerakita:recording",
                ).apply { setReferenceCounted(false) }
            }
            if (recordingWakeLock?.isHeld != true) {
                // Safety cap: 60 minutes max per session.
                recordingWakeLock?.acquire(60 * 60 * 1000L)
            }
        }
    }

    private fun releaseRecordingWakeLock() {
        runCatching {
            if (recordingWakeLock?.isHeld == true) {
                recordingWakeLock?.release()
            }
        }
    }

    private fun finishPendingSpeech() {
        runOnUiThread {
            val cb = pendingSpeechResult
            pendingSpeechResult = null
            cb?.success(null)
        }
    }

    private fun speak(text: String, lang: String, result: MethodChannel.Result) {
        finishPendingSpeech()
        pendingSpeechResult = result
        if (tts == null) {
            pendingSpeechText = text
            tts = TextToSpeech(this) { status ->
                if (status == TextToSpeech.SUCCESS) {
                    val locale = if (lang.startsWith("en", ignoreCase = true)) Locale.US else Locale("id", "ID")
                    val res = tts?.setLanguage(locale)
                    if (res == TextToSpeech.LANG_MISSING_DATA || res == TextToSpeech.LANG_NOT_SUPPORTED) {
                        tts?.language = Locale.getDefault()
                    }
                    tts?.setOnUtteranceProgressListener(object : UtteranceProgressListener() {
                        override fun onStart(utteranceId: String?) {}
                        override fun onDone(utteranceId: String?) {
                            finishPendingSpeech()
                        }
                        @Deprecated("Deprecated in Java")
                        override fun onError(utteranceId: String?) {
                            finishPendingSpeech()
                        }
                        override fun onError(utteranceId: String?, errorCode: Int) {
                            finishPendingSpeech()
                        }
                    })
                    ttsReady = true
                    pendingSpeechText?.let { pending ->
                        pendingSpeechText = null
                        tts?.speak(pending, TextToSpeech.QUEUE_FLUSH, null, "kk_voice_cue")
                    }
                } else {
                    pendingSpeechText = null
                    finishPendingSpeech()
                }
            }
            return
        }
        if (ttsReady) {
            tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "kk_voice_cue")
        } else {
            pendingSpeechText = text
        }
    }

    private fun stopSpeaking() {
        pendingSpeechText = null
        runCatching { tts?.stop() }
        finishPendingSpeech()
    }

    private fun playCountdownAudio() {
        stopCountdownAudio()
        runCatching {
            val afd = assets.openFd("start_recording.mp3")
            val player = MediaPlayer()
            player.setAudioAttributes(
                AudioAttributes.Builder()
                    .setUsage(AudioAttributes.USAGE_ASSISTANCE_SONIFICATION)
                    .setContentType(AudioAttributes.CONTENT_TYPE_SONIFICATION)
                    .build()
            )
            player.setDataSource(afd.fileDescriptor, afd.startOffset, afd.length)
            afd.close()
            player.setVolume(1.0f, 1.0f)
            player.setOnCompletionListener { mp ->
                runCatching { mp.release() }
                if (countdownPlayer === mp) countdownPlayer = null
            }
            player.prepare()
            player.start()
            countdownPlayer = player
        }
    }

    private fun stopCountdownAudio() {
        val player = countdownPlayer
        countdownPlayer = null
        if (player != null) {
            runCatching {
                if (player.isPlaying) player.stop()
                player.release()
            }
        }
    }

    private fun playCue(type: String) {
        activityScope.launch(Dispatchers.Default) {
            var tg: ToneGenerator? = null
            try {
                tg = ToneGenerator(AudioManager.STREAM_NOTIFICATION, 95)
                when (type) {
                    "tick" -> tg.startTone(ToneGenerator.TONE_PROP_BEEP, 90)
                    "start" -> {
                        tg.startTone(ToneGenerator.TONE_PROP_ACK, 180)
                        kotlinx.coroutines.delay(220)
                    }
                    "stop" -> {
                        tg.startTone(ToneGenerator.TONE_PROP_BEEP2, 160)
                        kotlinx.coroutines.delay(190)
                        tg.startTone(ToneGenerator.TONE_PROP_ACK, 240)
                        kotlinx.coroutines.delay(260)
                    }
                    "hand_warn" -> {
                        tg.startTone(ToneGenerator.TONE_PROP_NACK, 160)
                        kotlinx.coroutines.delay(180)
                    }
                    "error" -> {
                        tg.startTone(ToneGenerator.TONE_SUP_ERROR, 450)
                        kotlinx.coroutines.delay(480)
                    }
                }
            } catch (_: Throwable) {
            } finally {
                runCatching { tg?.release() }
            }
        }
    }

    private fun bindCamera(result: MethodChannel.Result) {
        val view = previewView ?: run {
            result.error("PREVIEW", "Preview kamera sudah ditutup", null)
            return
        }
        view.post {
            if (previewView !== view) {
                result.error("PREVIEW", "Preview kamera sudah ditutup", null)
                return@post
            }
            cameraManager.startCamera(view) { error ->
                if (error == null) result.success(cameraManager.getCameraCapabilities())
                else result.error("CAMERA", error.message, null)
            }
        }
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode == REQUEST_CODE_PERMISSIONS) {
            permissionResult?.let {
                if (allPermissionsGranted()) bindCamera(it)
                else it.error("PERMISSION", "Izin kamera dan mikrofon diperlukan untuk merekam.", null)
            }
            permissionResult = null
        }
    }

    private var narrationDir: File? = null
    private var narrationResult: MethodChannel.Result? = null
    private var consentResult: MethodChannel.Result? = null
    private var consentDir: File? = null

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: android.content.Intent?) {
        super.onActivityResult(requestCode, resultCode, data)
        if (requestCode == 43) {
            val result = narrationResult ?: return
            narrationResult = null
            val uri = data?.data
            if (resultCode != RESULT_OK || uri == null) { result.success(null); return }
            val dir = requireNotNull(narrationDir)
            activityScope.launch(Dispatchers.IO) {
                val version = java.util.UUID.randomUUID().toString()
                val part = File(dir, "$version.part")
                try {
                    dir.mkdirs()
                    requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                        part.outputStream().use { out -> input.copyTo(out) }
                    }
                    val info = com.example.kamerakita_mobile.episode.Mp4Inspector.inspect(part)
                    require(info["container"] == "video/mp4") { "Pilih video MP4" }
                    require((info["audio_tracks"] as Int) > 0) { "MP4 tidak memiliki trek audio" }
                    check(part.renameTo(File(dir, "$version.mp4"))) { "Gagal menyimpan versi narasi" }
                    withContext(Dispatchers.Main) {
                        if (!isFinishing && !isDestroyed) {
                            result.success(mapOf("version" to version, "specs" to info))
                        }
                    }
                } catch (e: Exception) {
                    withContext(Dispatchers.Main) {
                        if (!isFinishing && !isDestroyed) {
                            result.error("IMPORT", e.message ?: "Impor gagal", null)
                        }
                    }
                } finally { part.delete() }
            }
            return
        }
        if (requestCode != 42) return
        val result = consentResult ?: return
        consentResult = null
        val uri = data?.data
        if (resultCode != RESULT_OK || uri == null) { result.success(null); return }
        val dir = requireNotNull(consentDir)
        activityScope.launch(Dispatchers.IO) {
            var temporary: File? = null
            try {
                val ext = when(contentResolver.getType(uri)) {
                    "application/pdf" -> "pdf"
                    "image/jpeg" -> "jpg"
                    "image/png" -> "png"
                    else -> error("Gunakan PDF, JPG, atau PNG")
                }
                dir.mkdirs()
                val id = java.util.UUID.randomUUID()
                val part = File(dir, "$id.part")
                temporary = part
                requireNotNull(contentResolver.openInputStream(uri)).use { input ->
                    part.outputStream().use { out ->
                        val buf = ByteArray(65536)
                        var total = 0L
                        while (true) {
                            val n = input.read(buf)
                            if (n < 0) break
                            total += n
                            require(total <= 20L * 1024 * 1024) { "Batas formulir 20 MB" }
                            out.write(buf, 0, n)
                        }
                        require(total > 0)
                    }
                }
                check(part.renameTo(File(dir, "$id.$ext")))
                withContext(Dispatchers.Main) {
                    if (!isFinishing && !isDestroyed) result.success(true)
                }
            } catch (e: Exception) {
                withContext(Dispatchers.Main) {
                    if (!isFinishing && !isDestroyed) result.error("CONSENT", e.message, null)
                }
            } finally { temporary?.delete() }
        }
    }

    private fun finishCapture(data: Map<String, Any>?, error: String?) {
        recordingActive = false
        releaseRecordingWakeLock()
        if (error != null) {
            playCue("error")
        } else {
            playCue("stop")
        }
        val pending = pendingStopResult
        pendingStopResult = null
        if (pending == null) {
            lastFinalization = Pair(data, error)
            if (error != null && !isFinishing && !isDestroyed) {
                perceptionEventSink?.success(
                    mapOf("event" to "recording_error", "message" to error),
                )
            }
        } else if (error != null) {
            pending.error("RECORDING", error, null)
        } else {
            pending.success(data)
        }
    }

    
    override fun configureFlutterEngine(@NonNull flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        storage = PrivateCaptureStorage(this)
        encryptionManager = EncryptionManager()
        episodeManager = EpisodeManager(
            storage, KeystoreManager(), HashManager(), encryptionManager
        )
        
        sensorRecorder = SensorRecorder(this)
        
        handAnalyzer = HandAnalyzer(this) { count ->
            if (count != lastReportedHandCount) {
                lastReportedHandCount = count
                runOnUiThread {
                    if (!isFinishing && !isDestroyed) {
                        perceptionEventSink?.success(mapOf("hands" to count))
                    }
                }
            }
        }
        
        cameraManager = CameraManager(this, this, handAnalyzer)
        
        flutterEngine.platformViewsController.registry.registerViewFactory("kamerakita/preview",
            object : PlatformViewFactory(null) {
                override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
                    previewView = PreviewView(context).apply {
                        keepScreenOn = true
                        layoutParams = android.view.ViewGroup.LayoutParams(
                            android.view.ViewGroup.LayoutParams.MATCH_PARENT,
                            android.view.ViewGroup.LayoutParams.MATCH_PARENT
                        )
                        implementationMode = PreviewView.ImplementationMode.COMPATIBLE
                        scaleType = PreviewView.ScaleType.FIT_CENTER
                    }
                    setKeepScreenOn(true)
                    val view = requireNotNull(previewView)
                    return object : PlatformView {
                        override fun getView(): View = view
                        override fun dispose() {
                            if (previewView === view) {
                                previewView = null
                                if (!recordingActive) {
                                    setKeepScreenOn(false)
                                }
                                cameraManager.releasePreview()
                            }
                        }
                    }
                }
            })

        orientationManager = OrientationManager(this) { state ->
            runOnUiThread {
                orientationEventSink?.success(state)
            }
        }
        orientationManager.start()
        displayManager.registerDisplayListener(displayListener, null)

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, ORIENTATION_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    orientationEventSink = events
                    orientationEventSink?.success(orientationManager.currentState)
                }
                override fun onCancel(arguments: Any?) {
                    orientationEventSink = null
                }
            }
        )

        EventChannel(flutterEngine.dartExecutor.binaryMessenger, PERCEPTION_CHANNEL).setStreamHandler(
            object : EventChannel.StreamHandler {
                override fun onListen(arguments: Any?, events: EventChannel.EventSink?) {
                    perceptionEventSink = events
                    if (lastReportedHandCount >= 0) {
                        perceptionEventSink?.success(mapOf("hands" to lastReportedHandCount))
                    }
                }
                override fun onCancel(arguments: Any?) {
                    perceptionEventSink = null
                }
            }
        )

        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, METHOD_CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startCamera" -> {
                    lastReportedHandCount = -1
                    if (allPermissionsGranted()) {
                        bindCamera(result)
                    } else {
                        permissionResult = result
                        ActivityCompat.requestPermissions(this, REQUIRED_PERMISSIONS, REQUEST_CODE_PERMISSIONS)
                    }
                }
                "switchLens" -> {
                    val wide = call.argument<Boolean>("wide") ?: true
                    val view = previewView
                    if (view == null) {
                        result.error("PREVIEW", "Preview kamera tidak aktif", null)
                    } else {
                        view.post {
                            cameraManager.switchLens(wide, view) { error ->
                                if (error == null) result.success(cameraManager.getCameraCapabilities())
                                else result.error("LENS", error.message, null)
                            }
                        }
                    }
                }
                "setZoomRatio" -> {
                    val ratio = call.argument<Double>("ratio")?.toFloat() ?: 1.0f
                    cameraManager.setZoomRatio(ratio)
                    result.success(cameraManager.getCameraCapabilities())
                }
                "saveSecureData" -> {
                    val key = call.argument<String>("key")?.replace(Regex("[^a-zA-Z0-9_-]"), "_")
                    val value = call.argument<String>("value")
                    if (key.isNullOrEmpty() || value == null) {
                        result.error("ARG", "Key/value tidak valid", null)
                    } else {
                        activityScope.launch(Dispatchers.IO) {
                            try {
                                val secureDir = File(filesDir, "secure").apply { mkdirs() }
                                val tmp = File(secureDir, "$key.plain.tmp")
                                val enc = File(secureDir, "$key.enc")
                                tmp.writeText(value, Charsets.UTF_8)
                                try {
                                    encryptionManager.encryptFile(tmp, enc)
                                } finally {
                                    tmp.delete()
                                }
                                withContext(Dispatchers.Main) {
                                    if (!isFinishing && !isDestroyed) result.success(true)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    if (!isFinishing && !isDestroyed) result.error("SECURE_SAVE", e.message, null)
                                }
                            }
                        }
                    }
                }
                "readSecureData" -> {
                    val key = call.argument<String>("key")?.replace(Regex("[^a-zA-Z0-9_-]"), "_")
                    if (key.isNullOrEmpty()) {
                        result.success(null)
                    } else {
                        activityScope.launch(Dispatchers.IO) {
                            try {
                                val secureDir = File(filesDir, "secure")
                                val enc = File(secureDir, "$key.enc")
                                val out = if (enc.isFile) {
                                    val tmp = File(cacheDir, "${java.util.UUID.randomUUID()}_$key.txt")
                                    try {
                                        encryptionManager.decryptFile(enc, tmp)
                                        tmp.readText(Charsets.UTF_8)
                                    } finally {
                                        tmp.delete()
                                    }
                                } else null
                                withContext(Dispatchers.Main) {
                                    if (!isFinishing && !isDestroyed) result.success(out)
                                }
                            } catch (e: Exception) {
                                withContext(Dispatchers.Main) {
                                    if (!isFinishing && !isDestroyed) result.success(null)
                                }
                            }
                        }
                    }
                }
                "deleteSecureData" -> {
                    val key = call.argument<String>("key")?.replace(Regex("[^a-zA-Z0-9_-]"), "_")
                    if (!key.isNullOrEmpty()) {
                        File(File(filesDir, "secure"), "$key.enc").delete()
                    }
                    result.success(true)
                }
                "openPilot" -> {
                    val uri = android.net.Uri.parse(call.arguments as String)
                    val local = uri.host in setOf("localhost","127.0.0.1","10.0.2.2")
                    if (uri.scheme != "https" && !(local && uri.scheme == "http")) {
                        result.error("URL","Alamat portal tidak valid",null)
                    } else try {
                        startActivity(android.content.Intent(android.content.Intent.ACTION_VIEW, uri))
                        result.success(null)
                    } catch (e: android.content.ActivityNotFoundException) {
                        result.error("BROWSER","Browser tidak tersedia",null)
                    }
                }
                "appVersion" -> {
                    try {
                        val info = if (android.os.Build.VERSION.SDK_INT >= android.os.Build.VERSION_CODES.TIRAMISU) {
                            packageManager.getPackageInfo(packageName, PackageManager.PackageInfoFlags.of(0))
                        } else {
                            @Suppress("DEPRECATION")
                            packageManager.getPackageInfo(packageName, 0)
                        }
                        val code = androidx.core.content.pm.PackageInfoCompat.getLongVersionCode(info)
                        result.success("${info.versionName}+$code")
                    } catch (e: Exception) {
                        result.error("VERSION", e.message ?: "Gagal membaca versi aplikasi", null)
                    }
                }
                "imuStatus" -> result.success(sensorRecorder.status())
                "device" -> result.success(android.os.Build.MANUFACTURER + " " + android.os.Build.MODEL)
                "countries" -> result.success(java.util.Locale.getISOCountries().associateWith {
                    java.util.Locale("", it).getDisplayCountry(java.util.Locale.ENGLISH)
                })
                "inspect" -> {
                    val id = java.util.UUID.fromString(call.argument<String>("id")).toString()
                    activityScope.launch(Dispatchers.IO) {
                        val tempFiles = mutableListOf<File>()
                        try {
                            val clipDir = File(recordingsDir, id)
                            val cachedSpecs = File(clipDir, "specs.json")
                            val info: Map<String, Any?> = if (cachedSpecs.isFile) {
                                val json = JSONObject(cachedSpecs.readText())
                                json.keys().asSequence().associateWith { key ->
                                    if (json.isNull(key)) null else json.get(key)
                                }
                            } else {
                                val video = resolveClipFile(clipDir, "video.mp4", tempFiles)
                                    ?: error("Video tidak ditemukan")
                                val inspected = com.example.kamerakita_mobile.episode.Mp4Inspector.inspect(video)
                                runCatching { cachedSpecs.writeText(JSONObject(inspected).toString()) }
                                inspected
                            }
                            withContext(Dispatchers.Main) {
                                if (!isFinishing && !isDestroyed) result.success(info)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                if (!isFinishing && !isDestroyed) result.error("INSPECT", "MP4 tidak dapat diperiksa", null)
                            }
                        } finally {
                            tempFiles.forEach { it.delete() }
                        }
                    }
                }
                "inspectImu" -> {
                    val id = java.util.UUID.fromString(call.argument<String>("id")).toString()
                    activityScope.launch(Dispatchers.IO) {
                        val tempFiles = mutableListOf<File>()
                        try {
                            val clipDir = File(recordingsDir, id)
                            val manifestFile = File(clipDir, "manifest.json")
                            val manifestImu = if (manifestFile.isFile) {
                                runCatching { JSONObject(manifestFile.readText()).optJSONObject("imu") }.getOrNull()
                            } else null
                            val counts = if (manifestImu != null && manifestImu.has("accel_samples") && manifestImu.has("gyro_samples")) {
                                mapOf(
                                    "ACCEL" to manifestImu.optInt("accel_samples", 0),
                                    "GYRO" to manifestImu.optInt("gyro_samples", 0)
                                )
                            } else {
                                val csv = resolveClipFile(clipDir, "imu.csv", tempFiles)
                                if (csv == null) mapOf("ACCEL" to 0, "GYRO" to 0) else countImuSamples(csv)
                            }
                            withContext(Dispatchers.Main) {
                                if (!isFinishing && !isDestroyed) result.success(counts)
                            }
                        } catch (e: Exception) {
                            withContext(Dispatchers.Main) {
                                if (!isFinishing && !isDestroyed) result.success(emptyMap<String, Int>())
                            }
                        } finally {
                            tempFiles.forEach { it.delete() }
                        }
                    }
                }
                "prepareUploadFiles" -> {
                    val id = java.util.UUID.fromString(call.argument<String>("id")).toString()
                    activityScope.launch(Dispatchers.IO) {
                        try {
                            val clipDir = File(recordingsDir, id)
                            val uploadCacheDir = File(cacheDir, "upload/$id")
                            val plainVideo = File(clipDir, "video.mp4")
                            val encVideo = File(clipDir, "video.mp4.enc")
                            val videoPath = when {
                                plainVideo.isFile -> plainVideo.path
                                encVideo.isFile -> {
                                    uploadCacheDir.mkdirs()
                                    val out = File(uploadCacheDir, "video.mp4")
                                    encryptionManager.decryptFile(encVideo, out)
                                    out.path
                                }
                                else -> null
                            }
                            val plainImu = File(clipDir, "imu.csv")
                            val encImu = File(clipDir, "imu.csv.enc")
                            val imuPath = when {
                                plainImu.isFile -> plainImu.path
                                encImu.isFile -> {
                                    uploadCacheDir.mkdirs()
                                    val out = File(uploadCacheDir, "imu.csv")
                                    encryptionManager.decryptFile(encImu, out)
                                    out.path
                                }
                                else -> null
                            }
                            val plainFrameTs = File(clipDir, "frame_timestamps.csv")
                            val frameTsPath = if (plainFrameTs.isFile) plainFrameTs.path else null
                            withContext(Dispatchers.Main) {
                                if (!isFinishing && !isDestroyed) {
                                    val payload = mutableMapOf<String, Any?>(
                                        "video_path" to videoPath,
                                        "imu_path" to imuPath,
                                    )
                                    if (frameTsPath != null) {
                                        payload["frame_timestamps_path"] = frameTsPath
                                    }
                                    result.success(payload)
                                }
                            }
                        } catch (e: OutOfMemoryError) {
                            withContext(Dispatchers.Main) {
                                if (!isFinishing && !isDestroyed) {
                                    result.error(
                                        "PREPARE_UPLOAD_OOM",
                                        "Klip lama terenkripsi terlalu besar untuk RAM perangkat. Rekam ulang di versi terbaru agar langsung tersimpan tanpa dekripsi.",
                                        null,
                                    )
                                }
                            }
                        } catch (e: Throwable) {
                            withContext(Dispatchers.Main) {
                                if (!isFinishing && !isDestroyed) {
                                    result.error("PREPARE_UPLOAD", e.message ?: "Gagal menyiapkan berkas unggahan", null)
                                }
                            }
                        }
                    }
                }
                "cleanupUploadFiles" -> {
                    val id = java.util.UUID.fromString(call.argument<String>("id")).toString()
                    File(cacheDir, "upload/$id").deleteRecursively()
                    result.success(null)
                }
                "importNarration" -> {
                    if (narrationResult != null) { result.error("BUSY", "Pemilih video aktif", null); return@setMethodCallHandler }
                    val id = java.util.UUID.fromString(call.argument<String>("id")).toString()
                    val clip = File(recordingsDir, id)
                    if (!File(clip, "video.mp4").isFile && !File(clip, "video.mp4.enc").isFile) {
                        result.error("SOURCE", "Video asli tidak tersedia", null); return@setMethodCallHandler
                    }
                    narrationDir = File(clip, "narration")
                    narrationResult = result
                    try {
                        startActivityForResult(android.content.Intent(android.content.Intent.ACTION_OPEN_DOCUMENT).apply {
                            type = "video/mp4"
                            addCategory(android.content.Intent.CATEGORY_OPENABLE)
                        }, 43)
                    } catch(e: Exception) {
                        narrationResult = null
                        result.error("PICKER", e.message, null)
                    }
                }
                "consent" -> {
                    if (consentResult != null) { result.error("BUSY", "Pemilih dokumen aktif", null); return@setMethodCallHandler }
                    val id = java.util.UUID.fromString(call.argument<String>("id")).toString()
                    consentDir = File(File(recordingsDir, id), "consent")
                    consentResult = result
                    val intent = android.content.Intent(android.content.Intent.ACTION_OPEN_DOCUMENT).apply {
                        type = "*/*"
                        putExtra(android.content.Intent.EXTRA_MIME_TYPES, arrayOf("application/pdf", "image/jpeg", "image/png"))
                        addCategory(android.content.Intent.CATEGORY_OPENABLE)
                    }
                    startActivityForResult(intent, 42)
                }
                "sha256File" -> {
                    val path = call.argument<String>("path")?.trim().orEmpty()
                    if (path.isEmpty()) {
                        result.error("INVALID", "Missing file path", null)
                        return@setMethodCallHandler
                    }
                    val targetFile = File(path)
                    if (!targetFile.isFile) {
                        result.error("NOT_FOUND", "Berkas tidak ditemukan.", null)
                        return@setMethodCallHandler
                    }
                    activityScope.launch(Dispatchers.IO) {
                        val hash = runCatching { HashManager().computeSHA256(targetFile) }.getOrNull()
                        withContext(Dispatchers.Main) {
                            if (!isFinishing && !isDestroyed) {
                                if (hash != null) result.success(hash)
                                else result.error("HASH", "Gagal menghitung SHA-256 berkas.", null)
                            }
                        }
                    }
                }
                "deleteClip" -> {
                    val rawId = call.argument<String>("id")?.trim().orEmpty()
                    if (rawId.isEmpty() || rawId.contains("/") || rawId.contains("..")) {
                        result.error("INVALID", "ID klip tidak valid", null)
                        return@setMethodCallHandler
                    }
                    val dir = File(recordingsDir, rawId)
                    val deleted = !dir.exists() || dir.deleteRecursively()
                    if (deleted) {
                        result.success(true)
                    } else {
                        result.error("DELETE", "Gagal menghapus berkas klip lokal.", null)
                    }
                }
                "history" -> result.success(recordingsDir.listFiles().orEmpty()
                    .mapNotNull { dir ->
                        val plain = File(dir, "video.mp4")
                        val enc = File(dir, "video.mp4.enc")
                        when {
                            plain.isFile -> Pair(dir, plain)
                            enc.isFile -> Pair(dir, enc)
                            else -> null
                        }
                    }
                    .sortedByDescending { it.second.lastModified() }
                    .map { (dir, video) ->
                        val metaJson = runCatching { JSONObject(File(dir, "metadata.json").readText()) }.getOrNull()
                        val taskName = metaJson?.optString("task_name")?.ifEmpty { null }
                        val ownerUserId = metaJson?.optString("owner_user_id")?.ifEmpty { null }
                        val ownerEmail = metaJson?.optString("owner_email")?.ifEmpty { null }
                        val manifestJson = runCatching { JSONObject(File(dir, "manifest.json").readText()) }.getOrNull()
                        val durationNs = manifestJson?.optJSONObject("episode")?.optLong("video_duration_ns", 0L) ?: 0L
                        val reviewJson = runCatching { JSONObject(File(dir, "review.json").readText()) }.getOrNull()
                        val uploaded = reviewJson?.optBoolean("uploaded", false) ?: false
                        val localResult = reviewJson?.optString("local_result", "")?.ifEmpty { null }
                        mapOf(
                            "id" to dir.name,
                            "time" to video.lastModified(),
                            "directory" to dir.path,
                            "task" to taskName,
                            "owner_user_id" to ownerUserId,
                            "owner_email" to ownerEmail,
                            "duration_ms" to (durationNs / 1_000_000L),
                            "uploaded" to uploaded,
                            "local_result" to localResult
                        )
                    })
                "play" -> {
                    val id = java.util.UUID.fromString(call.argument<String>("id")).toString()
                    val version = call.argument<String>("version")
                    val clipDir = File(recordingsDir, id)
                    activityScope.launch(Dispatchers.IO) {
                        val tempFiles = mutableListOf<File>()
                        val selected = if (version == null) {
                            resolveClipFile(clipDir, "video.mp4", tempFiles)
                        } else {
                            File(clipDir, "narration/${java.util.UUID.fromString(version)}.mp4").takeIf { it.isFile }
                        }
                        withContext(Dispatchers.Main) {
                            if (isFinishing || isDestroyed) {
                                tempFiles.forEach { it.delete() }
                                return@withContext
                            }
                            if (selected == null || !selected.isFile) {
                                tempFiles.forEach { it.delete() }
                                result.error("MISSING", "Video tidak tersedia", null)
                                return@withContext
                            }
                            val video = VideoView(this@MainActivity)
                            val controller = MediaController(this@MainActivity)
                            video.setMediaController(controller)
                            video.setVideoPath(selected.path)
                            AlertDialog.Builder(this@MainActivity).setView(video).setPositiveButton("Tutup", null)
                                .create().apply {
                                    setOnDismissListener {
                                        video.stopPlayback()
                                        tempFiles.forEach { it.delete() }
                                    }
                                    show()
                                }
                            video.start()
                            result.success(null)
                        }
                    }
                }
                "getOrientation" -> {
                    result.success(orientationManager.currentState)
                }
                "playCue" -> {
                    val cueType = call.argument<String>("type") ?: "tick"
                    playCue(cueType)
                    result.success(null)
                }
                "speak" -> {
                    val text = call.argument<String>("text")?.trim().orEmpty()
                    val lang = call.argument<String>("lang") ?: "id-ID"
                    if (text.isNotEmpty()) {
                        speak(text, lang, result)
                    } else {
                        result.success(null)
                    }
                }
                "stopSpeaking" -> {
                    stopSpeaking()
                    result.success(null)
                }
                "playCountdownAudio" -> {
                    playCountdownAudio()
                    result.success(null)
                }
                "stopCountdownAudio" -> {
                    stopCountdownAudio()
                    result.success(null)
                }
                "startRecording" -> {
                    if (!orientationManager.isLandscape()) {
                        result.error("ORIENTATION_INVALID", "Must record in landscape", null)
                        return@setMethodCallHandler
                    }
                    
                    if (recordingActive) {
                        result.error("BUSY", "Sesi masih aktif.", null)
                        return@setMethodCallHandler
                    }
                    recordingsDir.mkdirs()
                    val availableBytes = runCatching {
                        StatFs(recordingsDir.absolutePath).availableBytes
                    }.getOrDefault(Long.MAX_VALUE)
                    if (availableBytes < 300L * 1024L * 1024L) {
                        playCue("error")
                        result.error(
                            "STORAGE_LOW",
                            "Penyimpanan HP hampir penuh (< 300 MB). Kosongkan ruang terlebih dahulu.",
                            null,
                        )
                        return@setMethodCallHandler
                    }

                    recordingActive = true
                    lastFinalization = null
                    setKeepScreenOn(true)
                    acquireRecordingWakeLock()
                    val initialOrientation = orientationManager.currentState
                    val rotation = if (initialOrientation == "LANDSCAPE_LEFT") Surface.ROTATION_90 else Surface.ROTATION_270
                    val sessionId = java.util.UUID.randomUUID().toString()
                    val dir = File(recordingsDir, sessionId)
                    dir.mkdirs()
                    val tempVideo = File(dir, "recording.partial.mp4")
                    val csv = File(dir, "imu.csv")
                    val frameTsCsv = File(dir, "frame_timestamps.csv")
                    var started = false
                    try {
                        val task = requireNotNull(call.argument<Map<String, Any>>("metadata"))
                        val mountValue = (task["mount"] as? String)?.trim()?.ifEmpty { null } ?: "head_mount"
                        val ownerUid = task["owner_user_id"]?.toString()?.trim()?.ifEmpty { null }
                        val ownerEmailClean = (task["owner_email"] as? String)?.trim()?.lowercase()?.ifEmpty { null }
                        val ownerEmailSha = ownerEmailClean?.let { HashManager().computeStringSHA256(it) }
                        val ownershipMeta = mutableMapOf<String, Any?>(
                            "app_bundle_id" to applicationContext.packageName,
                        ).apply {
                            if (ownerUid != null) put("owner_user_id", ownerUid)
                            if (ownerEmailSha != null) put("owner_email_sha256", ownerEmailSha)
                        }
                        val json = JSONObject(task)
                            .put("mount", mountValue)
                            .put("device", android.os.Build.MANUFACTURER + " " + android.os.Build.MODEL)
                        File(dir, "metadata.json").writeText(json.toString())
                        sensorRecorder.startRecording(csv)
                        handAnalyzer.startRecordingStats(frameTsCsv)
                        val sessionStartedAtNs = android.os.SystemClock.elapsedRealtimeNanos()
                        cameraManager.startRecording(tempVideo, rotation, {
                            started = true
                            playCue("start")
                            result.success(null)
                        }) { videoFile, stats, error ->
                            val videoFinalizedAtNs = android.os.SystemClock.elapsedRealtimeNanos()
                            val imuMeta = sensorRecorder.stopRecording()
                            val handScore = handAnalyzer.stopRecordingStats()

                            if (error == null && videoFile != null) {
                                val videoFirstPtsNs = (handScore["video_first_pts_ns"] as? Long) ?: 0L
                                val videoLastPtsNs = (handScore["video_last_pts_ns"] as? Long) ?: 0L
                                val videoFramesLogged = (handScore["video_frames_logged"] as? Int) ?: 0
                                val imuFirstNs = (imuMeta["first_timestamp_ns"] as? Long) ?: sensorRecorder.imuStartedAtNs
                                val imuLastNs = sensorRecorder.imuStoppedAtNs
                                val startOffsetMs = if (videoFirstPtsNs > 0L && imuFirstNs > 0L) {
                                    kotlin.math.round(((videoFirstPtsNs - imuFirstNs) / 1_000_000.0) * 100.0) / 100.0
                                } else {
                                    0.0
                                }

                                val syncMeta = mapOf<String, Any?>(
                                    "clock_source" to "elapsed_realtime_nanos",
                                    "video_first_pts_ns" to videoFirstPtsNs,
                                    "video_last_pts_ns" to videoLastPtsNs,
                                    "imu_first_ns" to imuFirstNs,
                                    "imu_last_ns" to imuLastNs,
                                    "start_offset_ms" to startOffsetMs,
                                    "video_frames_logged" to videoFramesLogged,
                                )

                                val sessionTiming = mapOf<String, Any?>(
                                    "session_id" to sessionId,
                                    "session_started_at_ns" to sessionStartedAtNs,
                                    "video_finalized_at_ns" to videoFinalizedAtNs,
                                    "video_duration_ns" to (stats?.recordedDurationNanos ?: 0L),
                                    "video_first_frame_timestamp_ns" to (if (videoFirstPtsNs > 0L) videoFirstPtsNs else null),
                                    "video_timestamp_source" to (if (videoFirstPtsNs > 0L) "ELAPSED_REALTIME_NANOS" else "NOT_AVAILABLE"),
                                    "imu_started_at_ns" to sensorRecorder.imuStartedAtNs,
                                    "imu_stopped_at_ns" to sensorRecorder.imuStoppedAtNs
                                )

                                @Suppress("UNCHECKED_CAST")
                                val qualityMeta = (handScore["quality"] as? Map<String, Any?>) ?: emptyMap()

                                val calibList = cameraManager.actualIntrinsicsMap["intrinsics"] as? List<*>
                                val fx = (calibList?.getOrNull(0) as? Number)?.toDouble()
                                val fy = (calibList?.getOrNull(1) as? Number)?.toDouble()
                                val cx = (calibList?.getOrNull(2) as? Number)?.toDouble()
                                val cy = (calibList?.getOrNull(3) as? Number)?.toDouble()

                                val camMeta = (mutableMapOf<String, Any?>(
                                    "mount" to mountValue,
                                    "lens" to (if (cameraManager.isUsingWide) "ultra_wide_0.5x" else "wide_1x"),
                                    "camera_id" to "0",
                                    "lens_facing" to "BACK",
                                    "sensor_orientation" to cameraManager.actualSensorOrientation,
                                    "ois_available" to (cameraManager.isOisSupported ?: false),
                                    "intrinsics_source" to (if (fx != null) "camera2_intrinsic_calibration" else "camera2_focal_fallback"),
                                ).apply {
                                    if (fx != null) put("fx", fx)
                                    if (fy != null) put("fy", fy)
                                    if (cx != null) put("cx", cx)
                                    if (cy != null) put("cy", cy)
                                } + cameraManager.actualIntrinsicsMap)

                                val capMeta = mapOf<String, Any?>(
                                    "orientation_required" to "LANDSCAPE",
                                    "orientation_at_start" to initialOrientation,
                                    "resolution" to cameraManager.actualResolution,
                                    "fps_requested" to cameraManager.actualFpsRequested,
                                    "fps_observed" to null,
                                    "fps_observed_status" to "NOT_AVAILABLE",
                                    "codec" to "H264",
                                    "perception" to handScore
                                )

                                // Phase 15: Run Heavy IO off Main Thread using lifecycle-bound CoroutineScope
                                activityScope.launch(Dispatchers.IO) {
                                    try {
                                        val saved = File(dir, "video.mp4")
                                        check(videoFile.renameTo(saved)) { "Gagal menyimpan MP4" }
                                        val specs = runCatching {
                                            com.example.kamerakita_mobile.episode.Mp4Inspector.inspect(saved)
                                        }.getOrNull()
                                        if (specs != null) {
                                            File(dir, "specs.json").writeText(JSONObject(specs).toString())
                                        }
                                        val enrichedCamMeta = camMeta.toMutableMap().apply {
                                            if (specs != null) {
                                                put("width", specs["width"])
                                                put("height", specs["height"])
                                            }
                                        }
                                        val finalPayload = episodeManager.finalizeEpisode(
                                            saved,
                                            csv,
                                            sessionTiming,
                                            capMeta,
                                            enrichedCamMeta,
                                            imuMeta,
                                            syncMeta,
                                            qualityMeta,
                                            ownershipMeta,
                                        )
                                        val jsonStr = org.json.JSONObject(finalPayload).toString()
                                        File(dir, "manifest.json").writeText(jsonStr)
                                        withContext(Dispatchers.Main) {
                                            if (!isFinishing && !isDestroyed) {
                                                finishCapture(mapOf("id" to sessionId, "directory" to dir.path), null)
                                            }
                                        }
                                    } catch (e: Exception) {
                                        withContext(Dispatchers.Main) {
                                            if (!isFinishing && !isDestroyed) {
                                                finishCapture(null, e.message ?: "Gagal menyimpan metadata")
                                            }
                                        }
                                    }
                                }
                            } else {
                                val message = error?.message ?: "Perekaman gagal"
                                if (!started) result.error("START", message, null)
                                finishCapture(null, message)
                            }
                        }
                    } catch (e: Exception) {
                        recordingActive = false
                        releaseRecordingWakeLock()
                        playCue("error")
                        sensorRecorder.stopRecording()
                        result.error("START", e.message, null)
                    }
                }
                "stopRecording" -> {
                    val completed = lastFinalization
                    if (completed != null) {
                        lastFinalization = null
                        if (completed.second == null) result.success(completed.first)
                        else result.error("RECORDING", completed.second, null)
                    } else if (!recordingActive || pendingStopResult != null) {
                        result.error("STATE", "Tidak ada sesi yang dapat dihentikan.", null)
                    } else {
                        pendingStopResult = result
                        cameraManager.stopRecording()
                    }
                }
                else -> {
                    result.notImplemented()
                }
            }
        }
    }

    private val displayManager get() = getSystemService(Context.DISPLAY_SERVICE) as android.hardware.display.DisplayManager
    private var lastDisplayRotation: Int = -1
    private val displayListener = object : android.hardware.display.DisplayManager.DisplayListener {
        override fun onDisplayAdded(id: Int) {}
        override fun onDisplayRemoved(id: Int) {}
        override fun onDisplayChanged(id: Int) {
            val view = previewView ?: return
            val display = view.display ?: return
            if (display.displayId != id) return
            val newRotation = display.rotation
            if (newRotation == lastDisplayRotation) return
            lastDisplayRotation = newRotation
            if (recordingActive) {
                cameraManager.updatePreviewRotation(newRotation)
            } else {
                view.post {
                    if (previewView === view && !recordingActive) {
                        cameraManager.startCamera(view, preferWide = cameraManager.isUsingWide) {}
                        view.requestLayout()
                    }
                }
            }
        }
    }

    private fun resolveClipFile(clipDir: File, fileName: String, tempFiles: MutableList<File>): File? {
        val plain = File(clipDir, fileName)
        if (plain.isFile) return plain
        val encrypted = File(clipDir, "$fileName.enc")
        if (!encrypted.isFile) return null
        val decryptDir = File(cacheDir, "decrypted").apply { mkdirs() }
        val temp = File(decryptDir, "${java.util.UUID.randomUUID()}_$fileName")
        encryptionManager.decryptFile(encrypted, temp)
        tempFiles.add(temp)
        return temp
    }

    private fun countImuSamples(csv: File): Map<String, Int> {
        var accel = 0
        var gyro = 0
        val last = mutableMapOf<String, Long>()
        var header = true
        csv.bufferedReader(Charsets.UTF_8).useLines { lines ->
            for (line in lines) {
                if (header) {
                    if (line.trim() != "timestamp,sensor,x,y,z") return emptyMap()
                    header = false
                    continue
                }
                val fields = line.split(',')
                if (fields.size != 5) return emptyMap()
                val sensor = fields[1]
                if (sensor != "ACCEL" && sensor != "GYRO") return emptyMap()
                val ts = fields[0].toLongOrNull() ?: return emptyMap()
                if (ts <= (last[sensor] ?: 0L)) return emptyMap()
                for (i in 2..4) {
                    val v = fields[i].toDoubleOrNull() ?: return emptyMap()
                    if (!v.isFinite()) return emptyMap()
                }
                last[sensor] = ts
                if (sensor == "ACCEL") accel++ else gyro++
            }
        }
        return mapOf("ACCEL" to accel, "GYRO" to gyro)
    }

    override fun onDestroy() {
        releaseRecordingWakeLock()
        setKeepScreenOn(false)
        stopCountdownAudio()
        runCatching { tts?.stop(); tts?.shutdown() }
        tts = null
        super.onDestroy()
        activityScope.cancel()
        displayManager.unregisterDisplayListener(displayListener)
        orientationManager.stop()
        cameraManager.close()
        handAnalyzer.close()
    }

    private fun allPermissionsGranted() = REQUIRED_PERMISSIONS.all {
        ContextCompat.checkSelfPermission(baseContext, it) == PackageManager.PERMISSION_GRANTED
    }

    companion object {
        private const val REQUEST_CODE_PERMISSIONS = 10
        private val REQUIRED_PERMISSIONS = arrayOf(
            Manifest.permission.CAMERA,
            Manifest.permission.RECORD_AUDIO,
        )
    }
}
