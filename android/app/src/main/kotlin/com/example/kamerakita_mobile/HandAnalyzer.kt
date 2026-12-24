package com.example.kamerakita_mobile

import android.content.Context
import android.graphics.Bitmap
import android.graphics.Matrix
import android.os.SystemClock
import androidx.camera.core.ImageAnalysis
import androidx.camera.core.ImageProxy
import com.google.mediapipe.framework.image.BitmapImageBuilder
import com.google.mediapipe.tasks.core.BaseOptions
import com.google.mediapipe.tasks.vision.core.RunningMode
import com.google.mediapipe.tasks.vision.handlandmarker.HandLandmarker
import com.google.mlkit.vision.common.InputImage
import com.google.mlkit.vision.face.FaceDetection
import com.google.mlkit.vision.face.FaceDetector
import com.google.mlkit.vision.face.FaceDetectorOptions
import java.io.BufferedWriter
import java.io.File
import java.io.FileWriter
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.math.max
import kotlin.math.min
import kotlin.math.roundToInt

class HandAnalyzer(context: Context, private val onHandCount: (Int) -> Unit) : ImageAnalysis.Analyzer {
    private var handLandmarker: HandLandmarker? = null
    private var faceDetector: FaceDetector? = null
    val isReady: Boolean get() = handLandmarker != null

    private var framesReceived = 0
    private var framesAnalyzed = 0
    private var framesDropped = 0
    private var framesWithHands = 0
    private var analysisLatencySumMs: Long = 0

    @Volatile
    private var isRecording = false
    @Volatile
    private var lastAnalyzedAtMs: Long = 0L
    @Volatile
    private var lastQualityAtMs: Long = 0L
    private val minAnalyzeIntervalMs = 250L // ~4 FPS
    private val minQualityIntervalMs = 1000L // ~1 FPS

    // Per-frame PTS log
    private val tsLock = Any()
    private var frameTsWriter: BufferedWriter? = null
    private var videoFrameIndex = 0
    private var videoFirstPtsNs = 0L
    private var videoLastPtsNs = 0L

    // Blur & Face PII (~1 FPS)
    private var blurScoreSum = 0.0
    private var blurScoreCount = 0
    private var blurScoreMin = Double.MAX_VALUE
    private var blurryFrameCount = 0

    private val faceInFlight = AtomicBoolean(false)
    @Volatile
    private var faceFramesAnalyzed = 0
    @Volatile
    private var faceFramesDetected = 0
    private val faceTimestampsMs = mutableListOf<Int>()

    init {
        try {
            val baseOptions = BaseOptions.builder()
                .setModelAssetPath("hand_landmarker.task")
                .build()
            val options = HandLandmarker.HandLandmarkerOptions.builder()
                .setBaseOptions(baseOptions)
                .setRunningMode(RunningMode.LIVE_STREAM)
                .setNumHands(2)
                .setMinHandDetectionConfidence(0.4f)
                .setMinHandPresenceConfidence(0.4f)
                .setMinTrackingConfidence(0.4f)
                .setResultListener { result, _ ->
                    val count = result.landmarks().size
                    onHandCount(count)

                    if (isRecording) {
                        framesAnalyzed++
                        if (count > 0) framesWithHands++
                    }
                }
                .setErrorListener { error ->
                    android.util.Log.e("HandAnalyzer", "MediaPipe error: ${error.message}", error)
                }
                .build()
            handLandmarker = HandLandmarker.createFromOptions(context, options)
        } catch (e: Throwable) {
            android.util.Log.e("HandAnalyzer", "MediaPipe init failed: ${e.message}", e)
            handLandmarker = null
        }

        try {
            val faceOpts = FaceDetectorOptions.Builder()
                .setPerformanceMode(FaceDetectorOptions.PERFORMANCE_MODE_FAST)
                .setLandmarkMode(FaceDetectorOptions.LANDMARK_MODE_NONE)
                .setClassificationMode(FaceDetectorOptions.CLASSIFICATION_MODE_NONE)
                .setMinFaceSize(0.12f)
                .build()
            faceDetector = FaceDetection.getClient(faceOpts)
        } catch (e: Throwable) {
            android.util.Log.e("HandAnalyzer", "ML Kit Face init failed: ${e.message}", e)
            faceDetector = null
        }
    }

    fun startRecordingStats(frameTsFile: File? = null) {
        synchronized(tsLock) {
            runCatching { frameTsWriter?.close() }
            frameTsWriter = if (frameTsFile != null) {
                runCatching {
                    BufferedWriter(FileWriter(frameTsFile), 8192).apply {
                        write("frame_index,pts_ns\n")
                    }
                }.getOrNull()
            } else {
                null
            }
            videoFrameIndex = 0
            videoFirstPtsNs = 0L
            videoLastPtsNs = 0L
        }
        framesReceived = 0
        framesAnalyzed = 0
        framesDropped = 0
        framesWithHands = 0
        analysisLatencySumMs = 0
        lastQualityAtMs = 0L
        blurScoreSum = 0.0
        blurScoreCount = 0
        blurScoreMin = Double.MAX_VALUE
        blurryFrameCount = 0
        faceFramesAnalyzed = 0
        faceFramesDetected = 0
        synchronized(faceTimestampsMs) { faceTimestampsMs.clear() }
        isRecording = true
    }

    fun stopRecordingStats(): Map<String, Any> {
        isRecording = false
        val firstPts: Long
        val lastPts: Long
        val loggedFrames: Int
        synchronized(tsLock) {
            runCatching {
                frameTsWriter?.flush()
                frameTsWriter?.close()
            }
            frameTsWriter = null
            firstPts = videoFirstPtsNs
            lastPts = videoLastPtsNs
            loggedFrames = videoFrameIndex
        }

        framesDropped = (framesReceived - framesAnalyzed).coerceAtLeast(0)
        val avgLatency = if (framesAnalyzed > 0) analysisLatencySumMs / framesAnalyzed else 0L
        val handRatio = if (framesAnalyzed > 0) framesWithHands.toDouble() / framesAnalyzed else 0.0
        val faceRatio = if (faceFramesAnalyzed > 0) faceFramesDetected.toDouble() / faceFramesAnalyzed else 0.0
        val blurMean = if (blurScoreCount > 0) blurScoreSum / blurScoreCount else 0.0
        val blurMin = if (blurScoreCount > 0) blurScoreMin else 0.0
        val blurryRatio = if (blurScoreCount > 0) blurryFrameCount.toDouble() / blurScoreCount else 0.0
        val faceTsCopy = synchronized(faceTimestampsMs) { faceTimestampsMs.toList() }

        return mapOf(
            "frames_received" to framesReceived,
            "frames_analyzed" to framesAnalyzed,
            "frames_dropped" to framesDropped,
            "frames_with_hands" to framesWithHands,
            "analysis_latency_ms" to avgLatency,
            "video_first_pts_ns" to firstPts,
            "video_last_pts_ns" to lastPts,
            "video_frames_logged" to loggedFrames,
            "quality" to mapOf(
                "hand_frames_analyzed" to framesAnalyzed,
                "hand_frames_detected" to framesWithHands,
                "hand_in_frame_ratio" to ((handRatio * 1000.0).roundToInt() / 1000.0),
                "face_frames_analyzed" to faceFramesAnalyzed,
                "face_frames_detected" to faceFramesDetected,
                "face_frame_ratio" to ((faceRatio * 1000.0).roundToInt() / 1000.0),
                "face_pii_detected" to (faceFramesDetected > 0),
                "face_timestamps_ms" to faceTsCopy,
                "blur_score_mean" to ((blurMean * 10.0).roundToInt() / 10.0),
                "blur_score_min" to ((blurMin * 10.0).roundToInt() / 10.0),
                "blurry_frame_ratio" to ((blurryRatio * 1000.0).roundToInt() / 1000.0),
            ),
        )
    }

    private fun computeBlurScore(bitmap: Bitmap): Double {
        val w = bitmap.width
        val h = bitmap.height
        if (w < 16 || h < 16) return 0.0
        val targetW = min(160, w)
        val targetH = min(90, h)
        val stepX = max(1, w / targetW)
        val stepY = max(1, h / targetH)
        val gridW = w / stepX
        val gridH = h / stepY
        if (gridW < 3 || gridH < 3) return 0.0

        val pixels = IntArray(w * h)
        bitmap.getPixels(pixels, 0, w, 0, 0, w, h)
        val gray = IntArray(gridW * gridH)
        for (gy in 0 until gridH) {
            val rowOffset = (gy * stepY) * w
            val gRow = gy * gridW
            for (gx in 0 until gridW) {
                val px = pixels[rowOffset + gx * stepX]
                val r = (px shr 16) and 0xFF
                val g = (px shr 8) and 0xFF
                val b = px and 0xFF
                gray[gRow + gx] = (77 * r + 150 * g + 29 * b) shr 8
            }
        }

        var sum = 0.0
        var sumSq = 0.0
        var count = 0
        for (y in 1 until (gridH - 1)) {
            val row = y * gridW
            for (x in 1 until (gridW - 1)) {
                val c = gray[row + x]
                val lap = (4 * c - gray[row + x - 1] - gray[row + x + 1] - gray[row - gridW + x] - gray[row + gridW + x]).toDouble()
                sum += lap
                sumSq += lap * lap
                count++
            }
        }
        if (count == 0) return 0.0
        val mean = sum / count
        return max(0.0, (sumSq / count) - (mean * mean))
    }

    override fun analyze(imageProxy: ImageProxy) {
        val ptsNs = imageProxy.imageInfo.timestamp
        if (isRecording && ptsNs > 0L) {
            synchronized(tsLock) {
                if (videoFirstPtsNs == 0L) videoFirstPtsNs = ptsNs
                videoLastPtsNs = ptsNs
                runCatching {
                    frameTsWriter?.write("$videoFrameIndex,$ptsNs\n")
                }
                videoFrameIndex++
            }
        }

        val nowMs = SystemClock.uptimeMillis()
        if (nowMs - lastAnalyzedAtMs < minAnalyzeIntervalMs) {
            imageProxy.close()
            return
        }
        lastAnalyzedAtMs = nowMs

        if (isRecording) {
            framesReceived++
        }

        val landmarker = handLandmarker
        if (landmarker == null && !isRecording) {
            imageProxy.close()
            return
        }

        val startTime = SystemClock.uptimeMillis()
        try {
            val rawBitmap = imageProxy.toBitmap()
            val rot = imageProxy.imageInfo.rotationDegrees
            val uprightBitmap = if (rot != 0) {
                val matrix = Matrix().apply { postRotate(rot.toFloat()) }
                val rotated = Bitmap.createBitmap(
                    rawBitmap,
                    0,
                    0,
                    rawBitmap.width,
                    rawBitmap.height,
                    matrix,
                    true,
                )
                rawBitmap.recycle()
                rotated
            } else {
                rawBitmap
            }

            if (landmarker != null) {
                val mpImage = BitmapImageBuilder(uprightBitmap).build()
                landmarker.detectAsync(mpImage, startTime)
            }

            if (isRecording && (nowMs - lastQualityAtMs >= minQualityIntervalMs)) {
                lastQualityAtMs = nowMs
                val blur = computeBlurScore(uprightBitmap)
                blurScoreSum += blur
                blurScoreCount++
                if (blur < blurScoreMin) blurScoreMin = blur
                if (blur < 40.0) blurryFrameCount++

                val detector = faceDetector
                if (detector != null && faceInFlight.compareAndSet(false, true)) {
                    val sampleElapsedMs = if (videoFirstPtsNs > 0L && ptsNs >= videoFirstPtsNs) {
                        ((ptsNs - videoFirstPtsNs) / 1_000_000L).toInt()
                    } else {
                        0
                    }
                    val input = InputImage.fromBitmap(uprightBitmap, 0)
                    detector.process(input)
                        .addOnSuccessListener { faces ->
                            faceFramesAnalyzed++
                            if (faces.isNotEmpty()) {
                                faceFramesDetected++
                                synchronized(faceTimestampsMs) {
                                    if (faceTimestampsMs.size < 600) {
                                        faceTimestampsMs.add(sampleElapsedMs)
                                    }
                                }
                            }
                        }
                        .addOnCompleteListener {
                            faceInFlight.set(false)
                        }
                }
            }

            if (isRecording) {
                analysisLatencySumMs += (SystemClock.uptimeMillis() - startTime)
            }
        } catch (e: Exception) {
            android.util.Log.e("HandAnalyzer", "Frame analyze failed: ${e.message}")
        } finally {
            imageProxy.close()
        }
    }

    fun close() {
        handLandmarker?.close()
        runCatching { faceDetector?.close() }
        synchronized(tsLock) {
            runCatching { frameTsWriter?.close() }
            frameTsWriter = null
        }
    }
}
