package com.example.kamerakita_mobile.sensors

import android.content.Context
import android.hardware.Sensor
import android.hardware.SensorEvent
import android.hardware.SensorEventListener
import android.hardware.SensorManager
import java.io.File
import java.io.FileOutputStream
import java.io.BufferedWriter
import android.os.SystemClock
import kotlin.math.sqrt

class SensorRecorder(context: Context) : SensorEventListener {
    private val sensorManager = context.getSystemService(Context.SENSOR_SERVICE) as SensorManager
    private val accel = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER)
    private val gyro = sensorManager.getDefaultSensor(Sensor.TYPE_GYROSCOPE)
    
    private var isRecording = false
    private var writer: BufferedWriter? = null
    
    // Metrics variables
    private var sampleCount = 0
    private var firstTimestampNs: Long = 0
    private var lastTimestampNs: Long = 0
    private val timestamps = mutableListOf<Long>()
    private val maxJitterSamples = 10_000

    var imuStartedAtNs: Long = 0
    var imuStoppedAtNs: Long = 0

    private var accelSamples = 0
    private var gyroSamples = 0
    private var lastAccel = 0L
    private var lastGyro = 0L

    fun status(): Map<String, Any> = mapOf(
        "accelerometer" to (accel != null), "gyroscope" to (gyro != null),
        "accel_samples" to accelSamples, "gyro_samples" to gyroSamples,
        "accel_live" to (isRecording && SystemClock.elapsedRealtimeNanos() - lastAccel < 2_000_000_000L),
        "gyro_live" to (isRecording && SystemClock.elapsedRealtimeNanos() - lastGyro < 2_000_000_000L)
    )

    fun startRecording(outputFile: File) {
        check(accel != null && gyro != null) { "Akselerometer dan giroskop diperlukan untuk sesi IMU." }
        accelSamples = 0
        gyroSamples = 0
        lastAccel = 0L
        lastGyro = 0L
        val fos = FileOutputStream(outputFile)
        writer = BufferedWriter(fos.writer(Charsets.UTF_8), 65536)
        writer?.write("timestamp,sensor,x,y,z\n")
        
        sampleCount = 0
        firstTimestampNs = 0
        lastTimestampNs = 0
        timestamps.clear()
        
        imuStartedAtNs = SystemClock.elapsedRealtimeNanos()
        
        check(sensorManager.registerListener(this, accel, SensorManager.SENSOR_DELAY_FASTEST)) { "Akselerometer gagal dimulai" }
        check(sensorManager.registerListener(this, gyro, SensorManager.SENSOR_DELAY_FASTEST)) { "Giroskop gagal dimulai" }
        isRecording = true
    }

    fun stopRecording(): Map<String, Any> {
        isRecording = false
        sensorManager.unregisterListener(this)
        writer?.close()
        writer = null
        
        imuStoppedAtNs = SystemClock.elapsedRealtimeNanos()
        
        // Calculate Metrics (Phase 5)
        var actualMeanRateHz = 0.0
        var medianIntervalNs: Long = 0
        var jitterStddevNs: Long = 0
        var minIntervalNs: Long = Long.MAX_VALUE
        var maxIntervalNs: Long = 0

        if (sampleCount > 1 && timestamps.isNotEmpty()) {
            val durationNs = lastTimestampNs - firstTimestampNs
            if (durationNs > 0) actualMeanRateHz = (sampleCount - 1).toDouble() / (durationNs / 1_000_000_000.0)
            
            val intervals = mutableListOf<Long>()
            for (i in 1 until timestamps.size) {
                val diff = timestamps[i] - timestamps[i - 1]
                intervals.add(diff)
                if (diff < minIntervalNs) minIntervalNs = diff
                if (diff > maxIntervalNs) maxIntervalNs = diff
            }
            intervals.sort()
            medianIntervalNs = intervals[intervals.size / 2]
            
            val meanInterval = intervals.average()
            var sumVariance = 0.0
            for (diff in intervals) {
                sumVariance += Math.pow(diff - meanInterval, 2.0)
            }
            jitterStddevNs = sqrt(sumVariance / intervals.size).toLong()
        }

        return mapOf(
            "accel_samples" to accelSamples,
            "gyro_samples" to gyroSamples,
            "requested_rate_hz" to "FASTEST", // SensorManager constant
            "actual_mean_rate_hz" to actualMeanRateHz,
            "median_interval_ns" to medianIntervalNs,
            "jitter_stddev_ns" to jitterStddevNs,
            "min_interval_ns" to if (minIntervalNs == Long.MAX_VALUE) 0 else minIntervalNs,
            "max_interval_ns" to maxIntervalNs,
            "sample_count" to sampleCount,
            "first_timestamp_ns" to firstTimestampNs,
            "last_timestamp_ns" to lastTimestampNs
        )
    }

    override fun onSensorChanged(event: SensorEvent?) {
        if (!isRecording || event == null) return
        
        val ts = event.timestamp
        if (firstTimestampNs == 0L) firstTimestampNs = ts
        lastTimestampNs = ts
        
        // Cap in-memory timestamps to prevent OOM & slow Main-thread sort on long recordings.
        if (timestamps.size < maxJitterSamples) {
            timestamps.add(ts)
        }
        sampleCount++
        if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) { accelSamples++; lastAccel = ts }
        else { gyroSamples++; lastGyro = ts }

        val sensorName = if (event.sensor.type == Sensor.TYPE_ACCELEROMETER) "ACCEL" else "GYRO"
        writer?.write("${ts},${sensorName},${event.values[0]},${event.values[1]},${event.values[2]}\n")
    }

    override fun onAccuracyChanged(sensor: Sensor?, accuracy: Int) {}
}
