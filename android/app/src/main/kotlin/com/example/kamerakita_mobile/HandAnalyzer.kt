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

class HandAnalyzer(context: Context, private val onHandCount: (Int) -> Unit) : ImageAnalysis.Analyzer {
    private var handLandmarker: HandLandmarker? = null
    val isReady: Boolean get() = handLandmarker != null

    private var framesReceived = 0
    private var framesAnalyzed = 0
    private var framesDropped = 0
    private var framesWithHands = 0
    private var analysisLatencySumMs: Long = 0
    private var isRecording = false
    @Volatile
    private var lastAnalyzedAtMs: Long = 0L
    private val minAnalyzeIntervalMs = 250L // ~4 FPS: prevents thermal/OOM overload on long recordings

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
    }

    fun startRecordingStats() {
        framesReceived = 0
        framesAnalyzed = 0
        framesDropped = 0
        framesWithHands = 0
        analysisLatencySumMs = 0
        isRecording = true
    }

    fun stopRecordingStats(): Map<String, Any> {
        isRecording = false
        framesDropped = framesReceived - framesAnalyzed
        if (framesDropped < 0) framesDropped = 0

        val avgLatency = if (framesAnalyzed > 0) analysisLatencySumMs / framesAnalyzed else 0

        return mapOf(
            "frames_received" to framesReceived,
            "frames_analyzed" to framesAnalyzed,
            "frames_dropped" to framesDropped,
            "frames_with_hands" to framesWithHands,
            "analysis_latency_ms" to avgLatency
        )
    }

    override fun analyze(imageProxy: ImageProxy) {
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
        if (landmarker == null) {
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
            val mpImage = BitmapImageBuilder(uprightBitmap).build()
            landmarker.detectAsync(mpImage, startTime)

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
    }
}
