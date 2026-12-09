package com.niarim.niarim

import java.io.File
import java.io.RandomAccessFile

/**
 * Defensive native-side validation for Irodori reference audio.
 * Accepts only RIFF/WAVE PCM 16/24/32-bit or IEEE float32, 8–192 kHz,
 * mono/stereo, with 5–120 seconds combined. No audio is uploaded.
 */
object IrodoriReferenceWavValidator {
    private const val MIN_SECONDS = 5L
    private const val MAX_SECONDS = 120L
    private const val MAX_FILES = 32
    private const val MAX_FILE_BYTES = 256L * 1024L * 1024L

    fun validate(files: List<File>): String? {
        if (files.isEmpty() || files.size > MAX_FILES) {
            return "Choose between 1 and 32 reference WAV files."
        }
        var totalMicros = 0L
        for (file in files) {
            val duration = try {
                readDurationMicros(file)
            } catch (error: Exception) {
                return error.message ?: "A reference WAV file is invalid."
            }
            totalMicros += duration
            if (totalMicros > MAX_SECONDS * 1_000_000L) {
                return "The combined reference audio exceeds 120 seconds."
            }
        }
        if (totalMicros < MIN_SECONDS * 1_000_000L) {
            return "The combined reference audio must be at least 5 seconds."
        }
        return null
    }

    private fun readDurationMicros(file: File): Long {
        if (!file.isFile || file.length() <= 44L || file.length() > MAX_FILE_BYTES ||
            !file.name.endsWith(".wav", ignoreCase = true)) {
            throw IllegalArgumentException("Select a WAV file between 45 bytes and 256 MB.")
        }
        RandomAccessFile(file, "r").use { input ->
            val length = input.length()
            val header = ByteArray(12)
            input.readFully(header)
            if (String(header, 0, 4, Charsets.US_ASCII) != "RIFF" ||
                String(header, 8, 4, Charsets.US_ASCII) != "WAVE") {
                throw IllegalArgumentException("Only standard RIFF/WAVE files are supported.")
            }
            val riffEnd = uint32(header, 4) + 8L
            if (riffEnd < 12L || riffEnd > length) {
                throw IllegalArgumentException("The WAV RIFF size is inconsistent.")
            }

            var formatTag = -1
            var channels = 0
            var sampleRate = 0L
            var byteRate = 0L
            var blockAlign = 0
            var bitsPerSample = 0
            var dataBytes = -1L
            var position = 12L
            while (position < riffEnd) {
                if (riffEnd - position < 8L) {
                    throw IllegalArgumentException("A WAV chunk header is truncated.")
                }
                input.seek(position)
                val chunkHeader = ByteArray(8)
                input.readFully(chunkHeader)
                val chunkName = String(chunkHeader, 0, 4, Charsets.US_ASCII)
                val chunkSize = uint32(chunkHeader, 4)
                val chunkStart = position + 8L
                val next = chunkStart + chunkSize + (chunkSize and 1L)
                if (next > riffEnd) {
                    throw IllegalArgumentException("A WAV chunk exceeds the RIFF boundary.")
                }
                when (chunkName) {
                    "fmt " -> {
                        if (formatTag != -1 || chunkSize < 16L) {
                            throw IllegalArgumentException("WAV format information is missing or duplicated.")
                        }
                        input.seek(chunkStart)
                        formatTag = readU16(input)
                        channels = readU16(input)
                        sampleRate = readU32(input)
                        byteRate = readU32(input)
                        blockAlign = readU16(input)
                        bitsPerSample = readU16(input)
                        if (formatTag == 0xfffe && chunkSize >= 40L) {
                            input.seek(chunkStart + 24L)
                            formatTag = readU16(input)
                        }
                    }
                    "data" -> {
                        if (dataBytes != -1L) {
                            throw IllegalArgumentException("The WAV contains multiple data chunks.")
                        }
                        dataBytes = chunkSize
                    }
                }
                position = next
            }

            val pcm = formatTag == 1 && bitsPerSample in listOf(16, 24, 32)
            val float = formatTag == 3 && bitsPerSample == 32
            if ((!pcm && !float) || channels !in 1..2 ||
                sampleRate !in 8_000L..192_000L || byteRate <= 0L ||
                blockAlign <= 0 || dataBytes <= 0L) {
                throw IllegalArgumentException(
                    "WAV must be mono/stereo 8–192 kHz, 16/24/32-bit PCM or 32-bit float.",
                )
            }
            val bytesPerSample = bitsPerSample / 8
            val expectedAlign = channels * bytesPerSample
            val expectedRate = sampleRate * expectedAlign
            if (blockAlign != expectedAlign || byteRate != expectedRate ||
                dataBytes % blockAlign.toLong() != 0L) {
                throw IllegalArgumentException("The WAV sample format and data size do not match.")
            }
            val duration = dataBytes * 1_000_000L / byteRate
            if (duration <= 0L) {
                throw IllegalArgumentException("The WAV playback duration could not be determined.")
            }
            return duration
        }
    }

    private fun readU16(input: RandomAccessFile): Int {
        val a = input.read()
        val b = input.read()
        if (a < 0 || b < 0) throw IllegalArgumentException("A WAV header is truncated.")
        return a or (b shl 8)
    }

    private fun readU32(input: RandomAccessFile): Long {
        val a = input.read()
        val b = input.read()
        val c = input.read()
        val d = input.read()
        if (a < 0 || b < 0 || c < 0 || d < 0) {
            throw IllegalArgumentException("A WAV header is truncated.")
        }
        return a.toLong() or (b.toLong() shl 8) or
            (c.toLong() shl 16) or (d.toLong() shl 24)
    }

    private fun uint32(bytes: ByteArray, offset: Int): Long =
        (bytes[offset].toLong() and 0xffL) or
            ((bytes[offset + 1].toLong() and 0xffL) shl 8) or
            ((bytes[offset + 2].toLong() and 0xffL) shl 16) or
            ((bytes[offset + 3].toLong() and 0xffL) shl 24)
}
