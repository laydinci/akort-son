package com.laydinci.akort

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import android.media.AudioFormat
import android.media.AudioRecord
import android.media.MediaRecorder
import kotlinx.coroutines.*
import kotlin.coroutines.CoroutineContext

class MainActivity : FlutterActivity(), CoroutineScope {
    private val CHANNEL = "com.laydinci.akort/tuner"
    private var audioRecord: AudioRecord? = null
    private var isRecording = false
    private val job = Job()
    
    override val coroutineContext: CoroutineContext
        get() = Dispatchers.Main + job

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL).setMethodCallHandler { call, result ->
            when (call.method) {
                "startTuner" -> {
                    launch {
                        try {
                            startAudioRecording()
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("TUNER_ERROR", "Tuner başlatılamadı: ${e.message}", null)
                        }
                    }
                }
                "stopTuner" -> {
                    launch {
                        try {
                            stopAudioRecording()
                            result.success(null)
                        } catch (e: Exception) {
                            result.error("TUNER_ERROR", "Tuner durdurulamadı: ${e.message}", null)
                        }
                    }
                }
                else -> result.notImplemented()
            }
        }
    }

    private fun startAudioRecording() {
        if (isRecording) return

        val sampleRate = 44100
        val channelConfig = AudioFormat.CHANNEL_IN_MONO
        val audioFormat = AudioFormat.ENCODING_PCM_FLOAT
        
        val bufferSize = AudioRecord.getMinBufferSize(sampleRate, channelConfig, audioFormat)
        
        audioRecord = AudioRecord(
            MediaRecorder.AudioSource.MIC,
            sampleRate,
            channelConfig,
            audioFormat,
            bufferSize
        )

        audioRecord?.startRecording()
        isRecording = true
    }

    private fun stopAudioRecording() {
        audioRecord?.apply {
            if (recordingState == AudioRecord.RECORDSTATE_RECORDING) {
                stop()
            }
            release()
        }
        audioRecord = null
        isRecording = false
    }

    override fun onDestroy() {
        stopAudioRecording()
        job.cancel()
        super.onDestroy()
    }
}
