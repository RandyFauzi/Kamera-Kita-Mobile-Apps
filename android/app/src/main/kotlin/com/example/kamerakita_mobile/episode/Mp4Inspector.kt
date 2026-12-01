package com.example.kamerakita_mobile.episode

import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import java.io.File
import kotlin.math.abs

object Mp4Inspector {
    fun inspect(video: File): Map<String, Any?> {
        val extractor = MediaExtractor()
        val metadata = MediaMetadataRetriever()
        try {
            extractor.setDataSource(video.path)
            metadata.setDataSource(video.path)
            val track = (0 until extractor.trackCount).first { index ->
                extractor.getTrackFormat(index).getString(MediaFormat.KEY_MIME)?.startsWith("video/") == true
            }
            val format = extractor.getTrackFormat(track)
            extractor.selectTrack(track)
            val timestamps = ArrayList<Long>()
            while (extractor.sampleTime >= 0) {
                timestamps.add(extractor.sampleTime)
                if (!extractor.advance()) break
            }
            // Samples with B-frames can arrive in decode order.
            timestamps.sort()
            val span = if (timestamps.size > 1) timestamps.last() - timestamps.first() else 0L
            val fps = if (span > 0) (timestamps.size - 1) * 1_000_000.0 / span else null
            val target = listOf(30, 60).firstOrNull { fps != null && abs(fps - it) < 0.15 }
            val cfr = target != null && timestamps.zipWithNext().all { (a, b) ->
                abs((b - a) - 1_000_000.0 / target) <= 1000
            }
            val width = format.getInteger(MediaFormat.KEY_WIDTH)
            val height = format.getInteger(MediaFormat.KEY_HEIGHT)
            val rotation = metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION)?.toIntOrNull() ?: 0
            val swap = rotation == 90 || rotation == 270
            val audioTracks = (0 until extractor.trackCount).count { index ->
                extractor.getTrackFormat(index).getString(MediaFormat.KEY_MIME)?.startsWith("audio/") == true
            }
            return mapOf("audio_tracks" to audioTracks, "width" to if (swap) height else width, "height" to if (swap) width else height,
                "rotation" to rotation, "fps" to fps, "cfr" to cfr, "frames" to timestamps.size,
                "duration_ms" to metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_DURATION)?.toLongOrNull(),
                "container" to metadata.extractMetadata(MediaMetadataRetriever.METADATA_KEY_MIMETYPE),
                "codec" to format.getString(MediaFormat.KEY_MIME))
        } finally {
            extractor.release()
            metadata.release()
        }
    }
}
