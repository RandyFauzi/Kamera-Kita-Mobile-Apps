package com.example.kamerakita_mobile.episode

import com.example.kamerakita_mobile.security.HashManager
import com.example.kamerakita_mobile.security.KeystoreManager
import com.example.kamerakita_mobile.security.EncryptionManager
import com.example.kamerakita_mobile.storage.PrivateCaptureStorage
import java.io.File
import java.util.UUID

class EpisodeManager(
    private val storage: PrivateCaptureStorage,
    private val keystoreManager: KeystoreManager,
    private val hashManager: HashManager,
    private val encryptionManager: EncryptionManager
) {
    fun finalizeEpisode(
        videoFile: File,
        imuFile: File,
        sessionTiming: Map<String, Any?>,
        captureMetadata: Map<String, Any?>,
        cameraMetadata: Map<String, Any?>,
        imuMetadata: Map<String, Any?>,
        syncMetadata: Map<String, Any?> = emptyMap(),
        qualityMetadata: Map<String, Any?> = emptyMap(),
        ownershipMetadata: Map<String, Any?> = emptyMap(),
    ): Map<String, Any?> {
        val episodeId = UUID.randomUUID().toString()
        val videoHash = hashManager.computeSHA256(videoFile)
        val imuHash = hashManager.computeSHA256(imuFile)
        val frameTsFile = File(videoFile.parentFile, "frame_timestamps.csv")
        val frameTsHash = if (frameTsFile.isFile) hashManager.computeSHA256(frameTsFile) else null
        
        val keyInfo = keystoreManager.getOrCreateKeyInfo()
        val isHardware = (keyInfo["hardware_backed"] as? Boolean) == true
        
        val encryptedVideo = File(videoFile.parentFile, "video.mp4.enc")
        val encryptedImu = File(imuFile.parentFile, "imu.csv.enc")
        encryptionManager.encryptFile(videoFile, encryptedVideo)
        encryptionManager.encryptFile(imuFile, encryptedImu)
        storage.cleanupTempFiles(videoFile, imuFile)

        val baseManifest = mutableMapOf<String, Any?>(
            "schema_version" to "3.3",
            "platform" to "android",
            "episode" to mapOf(
                "episode_id" to episodeId,
                "session_id" to sessionTiming["session_id"]
            ) + sessionTiming,
            "ownership" to ownershipMetadata,
            "sync" to syncMetadata,
            "capture" to captureMetadata,
            "camera" to cameraMetadata,
            "imu" to imuMetadata,
            "quality" to qualityMetadata,
            "device_trust" to mapOf(
                "hardware_backed" to isHardware,
                "security_level" to keyInfo["security_level"],
                "strongbox" to keyInfo["strongbox"],
                "attestation_status" to (if (isHardware) "HARDWARE_KEYSTORE_ATTESTED" else "SOFTWARE_KEYSTORE"),
                "play_integrity_status" to "CLIENT_READY_PENDING_CLOUD_PROJECT"
            ),
            "storage" to mapOf(
                "encrypted" to true,
                "cipher" to "AES-256-GCM",
                "keystore_alias" to "KameraKitaDataKey"
            )
        )
        
        // 1. Construct canonical manifest without signature block
        val publicKeyPem = keystoreManager.getPublicKeyPem()
        val integrityBlock = mutableMapOf<String, Any?>(
            "video_sha256" to videoHash,
            "imu_sha256" to imuHash,
            "signature_algorithm" to keyInfo["algorithm"] as String
        )
        if (frameTsHash != null) {
            integrityBlock["frame_timestamps_sha256"] = frameTsHash
        }
        if (publicKeyPem != null) {
            integrityBlock["public_key_pem"] = publicKeyPem
        }
        baseManifest["integrity"] = integrityBlock

        // 2. Hash exact canonical bytes
        val canonicalBytes = CanonicalManifestSerializer.serialize(baseManifest).toByteArray(Charsets.UTF_8)
        val manifestHash = hashManager.computeStringSHA256(String(canonicalBytes))
        
        // 3. Sign the canonical payload
        val signatureBytes = keystoreManager.signData(canonicalBytes)
        val signatureHex = signatureBytes.joinToString("") { "%02x".format(it) }
        
        // 4. Append to final manifest representation
        integrityBlock["manifest_sha256"] = manifestHash
        integrityBlock["signature"] = signatureHex
        
        return baseManifest
    }
}
