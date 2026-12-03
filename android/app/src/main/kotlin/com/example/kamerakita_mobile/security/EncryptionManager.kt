package com.example.kamerakita_mobile.security

import android.security.keystore.KeyGenParameterSpec
import android.security.keystore.KeyProperties
import java.io.DataInputStream
import java.io.File
import java.io.FileInputStream
import java.io.FileOutputStream
import java.security.KeyStore
import javax.crypto.Cipher
import javax.crypto.KeyGenerator
import javax.crypto.SecretKey
import javax.crypto.spec.GCMParameterSpec

class EncryptionManager {
    private val keyAlias = "KameraKitaDataKey"
    private val gcmIvLengthBytes = 12
    private val gcmTagLengthBits = 128

    init {
        val keystore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        if (!keystore.containsAlias(keyAlias)) {
            val keyGenerator = KeyGenerator.getInstance(KeyProperties.KEY_ALGORITHM_AES, "AndroidKeyStore")
            val keyGenParameterSpec = KeyGenParameterSpec.Builder(
                keyAlias,
                KeyProperties.PURPOSE_ENCRYPT or KeyProperties.PURPOSE_DECRYPT
            ).setBlockModes(KeyProperties.BLOCK_MODE_GCM)
             .setEncryptionPaddings(KeyProperties.ENCRYPTION_PADDING_NONE)
             .build()
            keyGenerator.init(keyGenParameterSpec)
            keyGenerator.generateKey()
        }
    }

    fun encryptFile(inputFile: File, outputFile: File) {
        val keystore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val secretKey = keystore.getKey(keyAlias, null) as SecretKey

        val cipher = Cipher.getInstance("AES/GCM/NoPadding")
        cipher.init(Cipher.ENCRYPT_MODE, secretKey)
        val iv = cipher.iv
        require(iv.size == gcmIvLengthBytes) { "Unexpected GCM IV length: ${iv.size}" }

        val tempOut = File(outputFile.parentFile, "${outputFile.name}.part")
        try {
            FileOutputStream(tempOut).use { fos ->
                fos.write(iv)
                FileInputStream(inputFile).use { fis ->
                    val buffer = ByteArray(8192)
                    var bytesRead: Int
                    while (fis.read(buffer).also { bytesRead = it } != -1) {
                        val output = cipher.update(buffer, 0, bytesRead)
                        if (output != null) fos.write(output)
                    }
                    val outputBytes = cipher.doFinal()
                    if (outputBytes != null) fos.write(outputBytes)
                }
            }
            check(tempOut.renameTo(outputFile)) { "Gagal menyimpan berkas terenkripsi: ${outputFile.name}" }
        } finally {
            if (tempOut.exists()) tempOut.delete()
        }
    }

    fun decryptFile(inputFile: File, outputFile: File) {
        val keystore = KeyStore.getInstance("AndroidKeyStore").apply { load(null) }
        val secretKey = keystore.getKey(keyAlias, null) as SecretKey

        val tempOut = File(outputFile.parentFile, "${outputFile.name}.part")
        try {
            DataInputStream(FileInputStream(inputFile)).use { dis ->
                val iv = ByteArray(gcmIvLengthBytes)
                dis.readFully(iv)

                val cipher = Cipher.getInstance("AES/GCM/NoPadding")
                cipher.init(Cipher.DECRYPT_MODE, secretKey, GCMParameterSpec(gcmTagLengthBits, iv))

                FileOutputStream(tempOut).use { fos ->
                    val buffer = ByteArray(8192)
                    var bytesRead: Int
                    while (dis.read(buffer).also { bytesRead = it } != -1) {
                        val output = cipher.update(buffer, 0, bytesRead)
                        if (output != null) fos.write(output)
                    }
                    val outputBytes = cipher.doFinal()
                    if (outputBytes != null) fos.write(outputBytes)
                }
            }
            check(tempOut.renameTo(outputFile)) { "Gagal mendekripsi berkas: ${outputFile.name}" }
        } finally {
            if (tempOut.exists()) tempOut.delete()
        }
    }
}
