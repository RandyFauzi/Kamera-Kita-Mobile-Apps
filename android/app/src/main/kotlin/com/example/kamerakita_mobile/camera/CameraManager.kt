package com.example.kamerakita_mobile.camera

import android.Manifest
import android.annotation.SuppressLint
import android.content.Context
import android.content.pm.PackageManager
import android.hardware.camera2.CameraCharacteristics
import android.hardware.camera2.CaptureRequest
import android.util.Range
import android.util.Size
import androidx.camera.camera2.interop.Camera2CameraInfo
import androidx.camera.camera2.interop.Camera2Interop
import androidx.camera.core.*
import androidx.camera.lifecycle.ProcessCameraProvider
import androidx.camera.video.*
import androidx.camera.video.Recorder
import androidx.core.content.ContextCompat
import androidx.lifecycle.LifecycleOwner
import com.example.kamerakita_mobile.HandAnalyzer
import androidx.camera.view.PreviewView
import java.io.File
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors

class CameraManager(
    private val context: Context,
    private val lifecycleOwner: LifecycleOwner,
    private val handAnalyzer: HandAnalyzer? = null
) {
    private var videoCapture: VideoCapture<Recorder>? = null
    private var imageAnalysis: ImageAnalysis? = null
    private var recording: Recording? = null
    private val cameraExecutor: ExecutorService = Executors.newSingleThreadExecutor()
    private var preview: Preview? = null
    private var currentCamera: Camera? = null

    // Metadata extractors
    var actualSensorOrientation: Int = 0
    var actualResolution: String = "Unknown"
    var actualFpsRequested: Int = 30
    var isOisSupported: Boolean? = null
    var actualIntrinsicsMap: MutableMap<String, Any?> = mutableMapOf()
    var handTrackingAvailable: Boolean = false

    // Wide / Zoom capabilities
    var hasWideLens: Boolean = false
        private set
    var wideMode: String = "none" // "zoom", "physical", "none"
        private set
    var minZoomRatio: Float = 1.0f
        private set
    var maxZoomRatio: Float = 1.0f
        private set
    var currentZoomRatio: Float = 1.0f
        private set
    var wideLabel: String = "0.5x"
        private set
    var isUsingWide: Boolean = false
        private set

    private var wideCameraSelector: CameraSelector? = null
    private val normalCameraSelector: CameraSelector = CameraSelector.DEFAULT_BACK_CAMERA
    private var bindingGeneration = 0
    private var provider: ProcessCameraProvider? = null

    fun getCameraCapabilities(): Map<String, Any?> = mapOf(
        "has_wide" to hasWideLens,
        "wide_mode" to wideMode,
        "wide_label" to wideLabel,
        "min_zoom" to minZoomRatio.toDouble(),
        "max_zoom" to maxZoomRatio.toDouble(),
        "current_zoom" to currentZoomRatio.toDouble(),
        "is_wide" to isUsingWide,
        "hand_tracking_available" to handTrackingAvailable,
    )

    fun setZoomRatio(ratio: Float): Float {
        val clamped = ratio.coerceIn(minZoomRatio, maxZoomRatio)
        currentCamera?.cameraControl?.setZoomRatio(clamped)
        currentZoomRatio = clamped
        if (wideMode == "zoom") {
            isUsingWide = clamped < 0.95f
        }
        return clamped
    }

    fun switchLens(wide: Boolean, view: PreviewView, onReady: (Throwable?) -> Unit) {
        if (wideMode == "zoom") {
            setZoomRatio(if (wide) minZoomRatio else 1.0f)
            onReady(null)
            return
        }
        if (wideMode == "physical") {
            startCamera(view, preferWide = wide, onReady = onReady)
            return
        }
        onReady(null)
    }

    @SuppressLint("UnsafeOptInUsageError")
    private fun detectPhysicalWideSelector(cameraProvider: ProcessCameraProvider) {
        val backInfos = cameraProvider.availableCameraInfos.filter { info ->
            Camera2CameraInfo.from(info).getCameraCharacteristic(CameraCharacteristics.LENS_FACING) ==
                CameraCharacteristics.LENS_FACING_BACK
        }
        if (backInfos.size <= 1) return

        var defaultFocal: Float? = null
        var smallestFocal: Float? = null
        var wideCameraId: String? = null

        for (info in backInfos) {
            val c2 = Camera2CameraInfo.from(info)
            val focal = c2.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
                ?.firstOrNull() ?: continue
            if (defaultFocal == null) defaultFocal = focal
            if (smallestFocal == null || focal < smallestFocal) {
                smallestFocal = focal
                wideCameraId = c2.cameraId
            }
        }

        if (defaultFocal != null && smallestFocal != null && wideCameraId != null &&
            smallestFocal < defaultFocal * 0.85f
        ) {
            val targetId = wideCameraId
            wideCameraSelector = CameraSelector.Builder()
                .addCameraFilter { infos ->
                    infos.filter { Camera2CameraInfo.from(it).cameraId == targetId }
                }
                .build()
            hasWideLens = true
            wideMode = "physical"
            val approxRatio = (smallestFocal / defaultFocal).coerceIn(0.4f, 0.8f)
            wideLabel = "${String.format(java.util.Locale.US, "%.1f", approxRatio)}x"
        }
    }

    fun releasePreview() {
        bindingGeneration++
        provider?.unbindAll()
        preview = null
        videoCapture = null
        imageAnalysis = null
    }

    @SuppressLint("UnsafeOptInUsageError")
    fun startCamera(view: PreviewView, preferWide: Boolean = true, onReady: (Throwable?) -> Unit) {
        val generation = ++bindingGeneration
        val cameraProviderFuture = ProcessCameraProvider.getInstance(context)
        cameraProviderFuture.addListener({
            try {
                check(generation == bindingGeneration) { "Preview kamera sudah ditutup" }
                val cameraProvider = cameraProviderFuture.get()
                provider = cameraProvider

                if (wideMode == "none") {
                    detectPhysicalWideSelector(cameraProvider)
                }

                val previewBuilder = Preview.Builder()

                // Lock FPS and Disable OIS for Physical-AI Dataset consistency
                val extender = Camera2Interop.Extender(previewBuilder)
                extender.setCaptureRequestOption(CaptureRequest.CONTROL_AE_TARGET_FPS_RANGE, Range(30, 30))
                extender.setCaptureRequestOption(CaptureRequest.LENS_OPTICAL_STABILIZATION_MODE, CaptureRequest.LENS_OPTICAL_STABILIZATION_MODE_OFF)
                extender.setCaptureRequestOption(CaptureRequest.CONTROL_VIDEO_STABILIZATION_MODE, CaptureRequest.CONTROL_VIDEO_STABILIZATION_MODE_OFF)

                val cameraPreview = previewBuilder.setTargetAspectRatio(AspectRatio.RATIO_16_9).build().also {
                    preview = it
                    it.targetRotation = view.display.rotation
                    it.setSurfaceProvider(view.surfaceProvider)
                }

                val recorder = Recorder.Builder()
                    .setTargetVideoEncodingBitRate(8_000_000)
                    .setQualitySelector(
                        QualitySelector.from(
                            Quality.FHD,
                            FallbackStrategy.higherQualityOrLowerThan(Quality.FHD)
                        )
                    )
                    .build()
                videoCapture = VideoCapture.withOutput(recorder)

                // Setup ImageAnalysis for Hand Tracking (16:9 to match Preview & VideoCapture surface combo)
                var analysis: ImageAnalysis? = null
                if (handAnalyzer != null && handAnalyzer.isReady) {
                    analysis = ImageAnalysis.Builder()
                        .setTargetResolution(Size(640, 360))
                        .setTargetRotation(view.display.rotation)
                        .setBackpressureStrategy(ImageAnalysis.STRATEGY_KEEP_ONLY_LATEST)
                        .build()
                    analysis.setAnalyzer(cameraExecutor) { imageProxy ->
                        handAnalyzer.analyze(imageProxy)
                    }
                }
                imageAnalysis = analysis

                val usePhysicalWide = preferWide && wideMode == "physical" && wideCameraSelector != null
                val cameraSelector = if (usePhysicalWide) wideCameraSelector!! else normalCameraSelector

                cameraProvider.unbindAll()

                val useCases = mutableListOf<UseCase>(cameraPreview, videoCapture!!)
                if (analysis != null) useCases.add(analysis)

                currentCamera = try {
                    handTrackingAvailable = analysis != null
                    cameraProvider.bindToLifecycle(
                        lifecycleOwner, cameraSelector, *useCases.toTypedArray()
                    )
                } catch (e: IllegalArgumentException) {
                    // Fallback: some devices cannot bind Preview + VideoCapture + ImageAnalysis simultaneously
                    cameraProvider.unbindAll()
                    imageAnalysis = null
                    handTrackingAvailable = false
                    cameraProvider.bindToLifecycle(
                        lifecycleOwner, cameraSelector, cameraPreview, videoCapture!!
                    )
                }

                // Extract Metadata & Zoom/Wide capabilities
                val cameraInfo = currentCamera!!.cameraInfo
                val camera2Info = Camera2CameraInfo.from(cameraInfo)
                actualSensorOrientation = cameraInfo.sensorRotationDegrees

                val zoomState = cameraInfo.zoomState.value
                if (zoomState != null) {
                    minZoomRatio = zoomState.minZoomRatio
                    maxZoomRatio = zoomState.maxZoomRatio
                    if (minZoomRatio < 0.95f) {
                        hasWideLens = true
                        wideMode = "zoom"
                        wideLabel = "${String.format(java.util.Locale.US, "%.1f", minZoomRatio)}x"
                        if (preferWide) {
                            currentCamera!!.cameraControl.setZoomRatio(minZoomRatio)
                            currentZoomRatio = minZoomRatio
                            isUsingWide = true
                        } else {
                            currentCamera!!.cameraControl.setZoomRatio(1.0f)
                            currentZoomRatio = 1.0f
                            isUsingWide = false
                        }
                    } else {
                        currentZoomRatio = zoomState.zoomRatio
                        isUsingWide = usePhysicalWide
                    }
                }

                val availableOis = camera2Info.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_AVAILABLE_OPTICAL_STABILIZATION)
                isOisSupported = availableOis?.contains(CameraCharacteristics.LENS_OPTICAL_STABILIZATION_MODE_ON) ?: false

                // Priority 3: Intrinsics
                val focalLengths = camera2Info.getCameraCharacteristic(CameraCharacteristics.LENS_INFO_AVAILABLE_FOCAL_LENGTHS)
                val activeArray = camera2Info.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_ACTIVE_ARRAY_SIZE)
                val physicalSize = camera2Info.getCameraCharacteristic(CameraCharacteristics.SENSOR_INFO_PHYSICAL_SIZE)
                val intrinsicsCalib = camera2Info.getCameraCharacteristic(CameraCharacteristics.LENS_INTRINSIC_CALIBRATION)

                actualIntrinsicsMap = mutableMapOf<String, Any?>()
                actualIntrinsicsMap["focal_length_mm"] = focalLengths?.firstOrNull()
                actualIntrinsicsMap["active_array_width"] = activeArray?.width()
                actualIntrinsicsMap["active_array_height"] = activeArray?.height()
                actualIntrinsicsMap["physical_size_width_mm"] = physicalSize?.width
                actualIntrinsicsMap["physical_size_height_mm"] = physicalSize?.height
                actualIntrinsicsMap["intrinsics"] = intrinsicsCalib?.toList()
                actualIntrinsicsMap["intrinsics_status"] = if (intrinsicsCalib != null) "AVAILABLE" else "UNAVAILABLE"

                actualResolution = cameraPreview.resolutionInfo?.resolution.toString()
                onReady(null)
            } catch (exc: Exception) {
                onReady(exc)
            }

        }, ContextCompat.getMainExecutor(context))
    }

    fun updatePreviewRotation(rotation: Int) {
        preview?.targetRotation = rotation
        imageAnalysis?.targetRotation = rotation
    }

    @SuppressLint("MissingPermission")
    fun startRecording(outputFile: File, rotation: Int, onStarted: () -> Unit, onComplete: (File?, RecordingStats?, Throwable?) -> Unit) {
        val videoCapture = checkNotNull(this.videoCapture)
        videoCapture.targetRotation = rotation
        val recordingOptions = FileOutputOptions.Builder(outputFile).build()
        val hasAudioPermission = ContextCompat.checkSelfPermission(
            context,
            Manifest.permission.RECORD_AUDIO,
        ) == PackageManager.PERMISSION_GRANTED

        val pending = videoCapture.output
            .prepareRecording(context, recordingOptions)
            .let { if (hasAudioPermission) it.withAudioEnabled() else it }

        recording = pending
            .start(ContextCompat.getMainExecutor(context)) { recordEvent ->
                if (recordEvent is VideoRecordEvent.Start) onStarted()
                if (recordEvent is VideoRecordEvent.Finalize) {
                    if (!recordEvent.hasError()) {
                        onComplete(outputFile, recordEvent.recordingStats, null)
                    } else {
                        onComplete(null, recordEvent.recordingStats, recordEvent.cause)
                    }
                }
            }
    }

    fun stopRecording() {
        recording?.stop()
        recording = null
    }

    fun close() {
        cameraExecutor.shutdown()
        recording?.close()
    }
}
