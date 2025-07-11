import 'dart:async';
import 'dart:math';
import 'package:record/record.dart';
import 'package:pitch_detector_dart/pitch_detector.dart';
import 'package:pitch_detector_dart/pitch_detector_result.dart';
import 'package:permission_handler/permission_handler.dart';

class TunerServiceException implements Exception {
  final String message;
  TunerServiceException(this.message);
  @override
  String toString() => message;
}

class TunerService {
  final _audioRecorder = AudioRecorder();
  final _pitchDetector = PitchDetector();
  final _controller = StreamController<double>.broadcast();
  final _errorController = StreamController<String>.broadcast();
  
  static const int _sampleRate = 44100;
  static const int _bufferSize = 1024; // Daha hızlı yanıt için küçültüldü
  static const int _smoothingFactor = 2; // Daha hızlı yanıt için azaltıldı
  
  List<double> _recentPitches = [];
  bool _isInitialized = false;
  bool _isRunning = false;
  double _frequencySensitivity = 1.0;
  double _noiseThreshold = -40.0;
  StreamSubscription<List<int>>? _audioStreamSubscription;

  Stream<double> get onPitch => _controller.stream;
  Stream<String> get onError => _errorController.stream;
  bool get isRunning => _isRunning;

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      final hasPermission = await _audioRecorder.hasPermission();
      if (!hasPermission) {
        throw TunerServiceException('Mikrofon izni reddedildi');
      }
      
      _isInitialized = true;
    } catch (e) {
      _errorController.add('Başlatma hatası: $e');
      rethrow;
    }
  }

  Future<void> start() async {
    if (_isRunning) return;
    
    try {
      await initialize();
      
      // PCM stream'i başlat
      final stream = await _audioRecorder.startStream(
        const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
        ),
      );

      _audioStreamSubscription = stream.listen(
        (data) async {
          try {
            // PCM verisini float array'e dönüştür
            final samples = _convertInt16ToFloat32(data);
            await _processAudio(samples);
          } catch (e) {
            _errorController.add('Ses işleme hatası: $e');
          }
        },
        onError: (error) {
          _errorController.add('Ses kaydı hatası: $error');
        },
      );
      
      _isRunning = true;
    } catch (e) {
      _errorController.add('Tuner başlatılamadı: $e');
      throw TunerServiceException('Tuner başlatılamadı: $e');
          }
  }

  Future<void> stop() async {
    if (!_isRunning) return;
    
    try {
      await _audioStreamSubscription?.cancel();
      await _audioRecorder.stop();
      
      _isRunning = false;
      _recentPitches.clear();
    } catch (e) {
      _errorController.add('Tuner durdurulamadı: $e');
      throw TunerServiceException('Tuner durdurulamadı: $e');
    }
  }

  void dispose() {
    stop();
    _controller.close();
    _errorController.close();
  }

  void setFrequencySensitivity(double value) {
    _frequencySensitivity = value;
  }

  void setNoiseThreshold(double value) {
    _noiseThreshold = value;
  }

  Future<void> _processAudio(List<double> samples) async {
    try {
      // RMS değerini hesapla ve gürültü eşiğini kontrol et
      double rms = _calculateRMS(samples);
      if (rms < _noiseThreshold) {
        _controller.add(0.0); // Sessizlik durumunda 0 Hz gönder
        return;
      }

      final result = await _pitchDetector.getPitchFromFloatBuffer(samples);
      if (result.pitched) {
        final pitch = result.pitch;
        // Temel frekans filtreleme (aşırı değerleri kaldır)
        if (pitch >= 20.0 && pitch <= 4000.0) {
          _recentPitches.add(pitch);
          if (_recentPitches.length > _smoothingFactor) {
            _recentPitches.removeAt(0);
          }
          
          // Yumuşatılmış pitch hesapla
          double smoothedPitch;
          if (_recentPitches.length == _smoothingFactor) {
            smoothedPitch = _recentPitches.reduce((a, b) => a + b) / _recentPitches.length;
          } else {
            smoothedPitch = pitch; // Yeterli veri yoksa ham değeri kullan
          }
          
          // Önceki değerle karşılaştır ve ani değişimleri filtrele
          if (_previousPitch != null) {
            double maxChange = _previousPitch! * 0.25; // Max %25 değişim (daha hızlı yanıt)
            if ((smoothedPitch - _previousPitch!).abs() <= maxChange) {
              _previousPitch = smoothedPitch;
              _controller.add(smoothedPitch);
            } else {
              // Ani değişim varsa, önceki değere doğru yumuşat
              smoothedPitch = _previousPitch! + (smoothedPitch > _previousPitch! ? maxChange : -maxChange);
              _previousPitch = smoothedPitch;
              _controller.add(smoothedPitch);
            }
          } else {
            _previousPitch = smoothedPitch;
            _controller.add(smoothedPitch);
          }
        }
      } else {
        // Pitch bulunamadığında son değeri koru
        if (_previousPitch != null) {
          _controller.add(_previousPitch!);
        } else {
          _controller.add(0.0);
        }
      }
    } catch (e) {
      _errorController.add('Ses işleme hatası: $e');
      // Hata durumunda son değeri koru
      if (_previousPitch != null) {
        _controller.add(_previousPitch!);
      } else {
        _controller.add(0.0);
      }
    }
  }

  double? _previousPitch;

  double _calculateRMS(List<double> samples) {
    double sum = 0;
    for (var sample in samples) {
      sum += sample * sample;
    }
    return sqrt(sum / samples.length);
  }

  List<double> _convertInt16ToFloat32(List<int> int16Data) {
    final float32Data = List<double>.filled(int16Data.length ~/ 2, 0);
    for (var i = 0; i < float32Data.length; i++) {
      final int16Sample = (int16Data[i * 2] & 0xFF) | ((int16Data[i * 2 + 1] & 0xFF) << 8);
      float32Data[i] = int16Sample / 32768.0;
    }
    return float32Data;
  }

  double getFrequency(double pitch) {
    return pitch;
  }

  String getNote(double frequency) {
    if (frequency < 20) return '';
    
    const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    double baseFreq = 440.0; // A4 referans frekansı
    int baseNote = 9; // A notasının dizindeki konumu
    
    // Daha doğru nota hesaplama
    double steps = 12 * log(frequency / baseFreq) / log(2);
    int totalSteps = steps.round();
    int noteIndex = (baseNote + totalSteps) % 12;
    if (noteIndex < 0) noteIndex += 12;
    
    // Oktav hesaplama
    int octave = 4 + ((baseNote + totalSteps) ~/ 12);
    
    return '${notes[noteIndex]}$octave';
  }

  // Nota adından frekans hesaplama
  double getNoteFrequency(String note) {
    if (note.isEmpty) return 0.0;
    
    const noteValues = {
      'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5,
      'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11
    };
    
    final match = RegExp(r'([A-G]#?)(\d+)').firstMatch(note);
    if (match == null) return 0.0;
    
    final noteName = match.group(1)!;
    final octave = int.parse(match.group(2)!);
    final noteValue = noteValues[noteName]!;
    
    // A4 = 440 Hz referans
    final semitones = noteValue + (octave - 4) * 12 - 9; // A4'ten uzaklık
    return 440.0 * pow(2, semitones / 12.0);
  }

  // Cent hesaplama
  double calculateCents(double currentFreq, double targetFreq) {
    if (currentFreq <= 0 || targetFreq <= 0) return 0.0;
    return 1200 * log(currentFreq / targetFreq) / log(2);
  }

  // En yakın nota ve cent farkı
  Map<String, dynamic> analyzeFrequency(double frequency) {
    if (frequency < 20) {
      return {
        'note': '',
        'frequency': 0.0,
        'cents': 0.0,
        'octave': 0,
      };
    }
    
    const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    double baseFreq = 440.0; // A4 referans frekansı
    int baseNote = 9; // A notasının dizindeki konumu
    
    // Daha hassas hesaplama
    double steps = 12 * log(frequency / baseFreq) / log(2);
    int totalSteps = steps.round();
    int noteIndex = (baseNote + totalSteps) % 12;
    if (noteIndex < 0) noteIndex += 12;
    
    // Oktav hesaplama
    int octave = 4 + ((baseNote + totalSteps) ~/ 12);
    
    // Hedef frekans
    double targetFreq = 440.0 * pow(2, totalSteps / 12.0);
    
    // Cent farkı
    double cents = 1200 * log(frequency / targetFreq) / log(2);
    
    return {
      'note': '${notes[noteIndex]}$octave',
      'frequency': targetFreq,
      'cents': cents,
      'octave': octave,
    };
  }
} 