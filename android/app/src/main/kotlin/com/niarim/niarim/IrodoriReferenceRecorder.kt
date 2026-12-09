package com.niarim.niarim

import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import java.io.File
import java.io.RandomAccessFile
import java.util.concurrent.atomic.AtomicBoolean
import kotlin.concurrent.thread

/**
 * Records a local mono PCM16 WAV reference for Irodori voice-profile creation.
 * Audio never leaves the device. The WAV header is finalized after recording.
 */
class IrodoriReferenceRecorder {
    companion object {
        const val MAX_DURATION_SECONDS = 120
        private const val CHANNEL_CONFIG = AudioFormat.CHANNEL_IN_MONO
        private const val AUDIO_FORMAT = AudioFormat.ENCODING_PCM_16BIT
        private val SAMPLE_RATES = intArrayOf(24000, 16000, 44100, 48000)
    }

    private var recorder: AudioRecord? = null
    private var writerThread: Thread? = null
    private var outputFile: File? = null
    private val recording = AtomicBoolean(false)
    @Volatile private var failure: String? = null
    @Volatile private var dataBytes = 0L
    @Volatile private var sampleRate = 24000

    @Synchronized
    fun start(file: File): Map<String, Any> {
        check(!recording.get()) { "A reference recording is already in progress." }
        file.parentFile?.let {
            check(it.exists() || it.mkdirs()) { "Could not create the private audio directory." }
        }
        if (file.exists()) check(file.delete()) { "Could not replace the temporary recording." }

        var selected: AudioRecord? = null
        var selectedRate = 0
        var selectedBufferSize = 0
        for (rate in SAMPLE_RATES) {
            val minimum = AudioRecord.getMinBufferSize(rate, CHANNEL_CONFIG, AUDIO_FORMAT)
            if (minimum <= 0) continue
            try {
                val candidate = AudioRecord(
                    MediaRecorder.AudioSource.MIC,
                    rate,
                    CHANNEL_CONFIG,
                    AUDIO_FORMAT,
                    maxOf(minimum * 2, 4096),
                )
                if (candidate.state == AudioRecord.STATE_INITIALIZED) {
                    selected = candidate
                    selectedRate = rate
                    selectedBufferSize = maxOf(minimum * 2, 4096)
                    break
                }
                candidate.release()
            } catch (_: Exception) {
                selected?.release()
            }
        }
        val audioRecord = selected ?: throw IllegalStateException("This device cannot start a supported microphone recording.")
        try {
            RandomAccessFile(file, "rw").use { output ->
                output.setLength(0)
                output.write(ByteArray(44))
            }
            audioRecord.startRecording()
            check(audioRecord.recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                "The microphone did not start recording."
            }
        } catch (error: Exception) {
            audioRecord.release()
            file.delete()
            throw error
        }

        recorder = audioRecord
        outputFile = file
        sampleRate = selectedRate
        dataBytes = 0L
        failure = null
        recording.set(true)
        writerThread = thread(name = "irodori-reference-recording", isDaemon = true) {
            val buffer = ByteArray(selectedBufferSize)
            try {
                RandomAccessFile(file, "rw").use { output ->
                    output.seek(44)
                    val maximumBytes = selectedRate.toLong() * 2L * MAX_DURATION_SECONDS
                    while (recording.get()) {
                        val count = audioRecord.read(buffer, 0, buffer.size, AudioRecord.READ_BLOCKING)
                        if (count > 0) {
                            val allowed = minOf(count.toLong(), maximumBytes - dataBytes).toInt()
                            if (allowed > 0) {
                                output.write(buffer, 0, allowed)
                                dataBytes += allowed
                            }
                            if (dataBytes >= maximumBytes) recording.set(false)
                        } else if (count < 0 && recording.get()) {
                            throw IllegalStateException("Microphone recording failed (code $count).")
                        }
                    }
                    output.fd.sync()
                }
            } catch (error: Exception) {
                if (recording.get()) {
                    failure = error.message ?: "Microphone recording failed."
                }
                recording.set(false)
            }
        }
        return mapOf("sampleRate" to selectedRate, "maxDurationSeconds" to MAX_DURATION_SECONDS)
    }

    @Synchronized
    fun stop(): Map<String, Any> {
        val file = outputFile ?: throw IllegalStateException("There is no active reference recording.")
        recording.set(false)
        try {
            recorder?.let {
                if (it.recordingState == AudioRecord.RECORDSTATE_RECORDING) it.stop()
            }
        } catch (_: Exception) {
            // The writer is still joined and the resulting WAV is validated below.
        }
        val writer = writerThread
        writer?.join(5000)
        if (writer?.isAlive == true) {
            recorder?.release()
            recorder = null
            writerThread = null
            outputFile = null
            file.delete()
            throw IllegalStateException("The microphone did not stop in time.")
        }
        recorder?.release()
        recorder = null
        writerThread = null
        outputFile = null
        failure?.let {
            file.delete()
            throw IllegalStateException(it)
        }
        val bytes = dataBytes
        if (bytes <= 0L || bytes > sampleRate.toLong() * 2L * MAX_DURATION_SECONDS) {
            file.delete()
            throw IllegalStateException("The recording is empty or exceeds 120 seconds.")
        }
        try {
            RandomAccessFile(file, "rw").use { output ->
                writeWavHeader(output, bytes, sampleRate)
                output.fd.sync()
            }
        } catch (error: Exception) {
            file.delete()
            throw error
        }
        return mapOf(
            "path" to file.absolutePath,
            "durationMs" to (bytes * 1000L / (sampleRate.toLong() * 2L)),
            "sampleRate" to sampleRate,
            "bytes" to (bytes + 44L),
        )
    }

    @Synchronized
    fun cancel() {
        recording.set(false)
        try {
            recorder?.let {
                if (it.recordingState == AudioRecord.RECORDSTATE_RECORDING) it.stop()
            }
        } catch (_: Exception) {}
        try { writerThread?.join(5000) } catch (_: InterruptedException) {
            Thread.currentThread().interrupt()
        }
        recorder?.release()
        recorder = null
        writerThread = null
        outputFile?.delete()
        outputFile = null
        dataBytes = 0L
        failure = null
    }

    private fun writeWavHeader(output: RandomAccessFile, audioBytes: Long, rate: Int) {
        fun writeAscii(value: String) = output.write(value.toByteArray(Charsets.US_ASCII))
        fun writeU16(value: Int) {
            output.write(value and 0xff)
            output.write((value shr 8) and 0xff)
        }
        fun writeU32(value: Long) {
            output.write((value and 0xff).toInt())
            output.write(((value shr 8) and 0xff).toInt())
            output.write(((value shr 16) and 0xff).toInt())
            output.write(((value shr 24) and 0xff).toInt())
        }
        output.seek(0)
        writeAscii("RIFF")
        writeU32(audioBytes + 36L)
        writeAscii("WAVE")
        writeAscii("fmt ")
        writeU32(16)
        writeU16(1)
        writeU16(1)
        writeU32(rate.toLong())
        writeU32(rate.toLong() * 2L)
        writeU16(2)
        writeU16(16)
        writeAscii("data")
        writeU32(audioBytes)
    }
}
