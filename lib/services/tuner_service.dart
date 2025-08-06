import 'dart:async';
import 'dart:typed_data';
import 'package:flutter/foundation.dart';
import 'package:record/record.dart';

class PitchAnalysisResult {
  final double pitch;
  final double confidence;

  PitchAnalysisResult({required this.pitch, required this.confidence});
}

class TunerService {
  final _audioRecorder = AudioRecorder();
  final _controller = StreamController<PitchAnalysisResult>.broadcast();
  final _errorController = StreamController<String>.broadcast();

  static const int _sampleRate = 44100;

  bool _isInitialized = false;
  bool _isRunning = false;
  StreamSubscription<List<int>>? _audioStreamSubscription;

  Stream<PitchAnalysisResult> get onPitch => _controller.stream;
  Stream<String> get onError => _errorController.stream;
  bool get isRunning => _isRunning;

  Future<void> initialize() async {
    if (_isInitialized) return;
    try {
      if (!await _audioRecorder.hasPermission()) {
        _errorController.add("Mikrofon izni gerekli.");
      }
      _isInitialized = true;
    } catch (e) {
      _errorController.add("Tuner başlatılamadı: $e");
    }
  }

  Future<void> start() async {
    if (_isRunning) return;
    await initialize();

    if (!await _audioRecorder.hasPermission()) {
      _errorController.add("Mikrofon izni verilmedi.");
      return;
    }

    try {
      final stream = await _audioRecorder.startStream(const RecordConfig(
        encoder: AudioEncoder.pcm16bits,
        sampleRate: _sampleRate,
        numChannels: 1,
      ));

      _isRunning = true;

      // CRITICAL: Store subscription to prevent memory leaks
      _audioStreamSubscription = stream.listen(
        (data) {
          if (_isRunning) {  // Only process if still running
            _analyzeAudio(Uint8List.fromList(data));
          }
        },
        onError: (error) {
          _errorController.add("Ses akışında hata: $error");
          stop();
        },
        onDone: () {
          _isRunning = false;
        },
      );
    } catch (e) {
      _errorController.add("Dinleme başlatılamadı: $e");
    }
  }

  void _analyzeAudio(Uint8List audioData) {
    // Skip processing if not running (prevents unnecessary computation)
    if (!_isRunning) return;
    
    final samples = _convertBytesToSamples(audioData);
    
    // Skip empty or too small samples
    if (samples.length < 1024) return;
    
    final result = _getPitchYIN(samples);

    if (result != null && _isRunning) {
      _controller.add(result);
    }
  }

  Float32List _convertBytesToSamples(Uint8List bytes) {
    final int16List = bytes.buffer.asInt16List();
    final samples = Float32List(int16List.length);
    for (var i = 0; i < int16List.length; i++) {
      samples[i] = int16List[i] / 32767.0;
    }
    return samples;
  }

  PitchAnalysisResult? _getPitchYIN(Float32List samples) {
    // Optimize buffer size for better performance
    const maxBufferSize = 2048; // Limit buffer size to prevent excessive computation
    final yinBufferSize = (samples.length ~/ 2).clamp(512, maxBufferSize);
    
    if (yinBufferSize < 512) return null; // Skip too small buffers
    
    final yinBuffer = Float32List(yinBufferSize);
    
    double delta = 0.0;
    double runningSum = 0.0;
    
    yinBuffer[0] = 1.0;

    for (int tau = 1; tau < yinBufferSize; tau++) {
      double squaredDifference = 0;
      for (int i = 0; i < yinBufferSize; i++) {
        // Bu satırın çökmemesi için döngülerin ve tampon boyutlarının doğru olması gerekir.
        // Yukarıdaki düzeltme bunu sağlar.
        delta = samples[i] - samples[i + tau];
        squaredDifference += delta * delta;
      }
      runningSum += squaredDifference;
      if (runningSum == 0) {
        yinBuffer[tau] = 1.0;
      } else {
        yinBuffer[tau] = squaredDifference * tau / runningSum;
      }
    }

    const double threshold = 0.15;
    
    for (int tau = 2; tau < yinBufferSize; tau++) {
      if (yinBuffer[tau] < threshold) {
        while (tau + 1 < yinBufferSize && yinBuffer[tau + 1] < yinBuffer[tau]) {
          tau++;
        }
        
        final confidence = 1.0 - yinBuffer[tau];
        final pitch = _sampleRate / tau;

        // Debug: Sadece gerektiğinde
        // if (pitch >= 430 && pitch <= 450) {
        //   print("🎯 A4 DEBUG: Pitch: ${pitch.toStringAsFixed(2)}Hz, Confidence: ${confidence.toStringAsFixed(3)}");
        // }
        
        if (pitch < 30 || pitch > 1500 || confidence < 0.3) { // Confidence 0.5 -> 0.3 (A4 için)
            return null;
        }

        return PitchAnalysisResult(pitch: pitch, confidence: confidence);
      }
    }

    return null;
  }



  Future<void> stop() async {
    if (!_isRunning) return;
    _isRunning = false;
    
    // Cancel stream subscription first to prevent memory leaks
    await _audioStreamSubscription?.cancel();
    _audioStreamSubscription = null;
    
    // Then stop the recorder
    await _audioRecorder.stop();
  }

  void dispose() {
    if (_isRunning) {
      // If still running, stop without await (dispose cannot be async)
      _isRunning = false;
      _audioStreamSubscription?.cancel();
      _audioRecorder.stop();
    }
    
    _controller.close();
    _errorController.close();
    _audioRecorder.dispose();
  }
} 

 

 