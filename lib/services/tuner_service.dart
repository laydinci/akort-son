import 'dart:async';
import 'dart:math';
import 'package:record/record.dart';

// ============================================================================
// YENİ FFT TABANLI TUNER SERVICE
// ============================================================================
class TunerService {
  final _audioRecorder = AudioRecorder();
  final _controller = StreamController<double>.broadcast();
  final _errorController = StreamController<String>.broadcast();
  
  // FFT PARAMETRELERİ
  static const int _sampleRate = 44100;
  static const int _bufferSize = 512; // 2048 → 512 (performans için küçültüldü)
  static const double _minValidRms = 0.0001; // 0.003 → 0.0001 (çok daha hassas)
  
  // STATE
  bool _isInitialized = false;
  bool _isRunning = false;
  StreamSubscription? _audioSubscription;
  
  // SMOOTHING
  double _lastFrequency = 0.0;
  String _lastNote = '';
  List<double> _recentFreqs = [];
  
  // ENSTRÜMAN TİPİ
  String _currentInstrumentType = 'guitar';

  Stream<double> get onPitch => _controller.stream;
  Stream<String> get onError => _errorController.stream;
  bool get isRunning => _isRunning;

  Future<void> initialize() async {
    if (_isInitialized) return;
    
    try {
      // Just Audio otomatik initialize oluyor
      _isInitialized = true;
      print('⚡ YENİ FFT TunerService initialized');
    } catch (e) {
      _errorController.add('Başlatma hatası: $e');
      rethrow;
    }
  }

  Future<void> start() async {
    if (_isRunning) return;
    
    try {
      // İzin kontrolü
      if (!await _audioRecorder.hasPermission()) {
        print('🎤 Microphone permission not granted');
        _errorController.add('Mikrofon izni gerekli');
        return;
      }
      
      await initialize();
      
      // Just Audio ile mikrofon dinleme (basit simülasyon)
      // Gerçek mikrofon için daha gelişmiş implementasyon gerekli
      
      // Gerçek mikrofon dinleme - HATA YÖNETİMİ İLE
      try {
        final stream = await _audioRecorder.startStream(const RecordConfig(
          encoder: AudioEncoder.pcm16bits,
          sampleRate: _sampleRate,
          numChannels: 1,
        ));
        
        _audioSubscription = stream.listen((data) {
          // Ham ses verisini List<double>'a çevir
          List<double> samples = _convertInt16ToFloat32(data);
          _processAudioData(samples);
        }, onError: (error) {
          print('🎤 Audio stream error: $error');
          _errorController.add('Mikrofon hatası: $error');
        });
        
        print('🎤 Microphone started successfully');
      } catch (e) {
        print('🎤 Failed to start microphone: $e');
        _errorController.add('Mikrofon başlatılamadı: $e');
        throw e;
      }
      _isRunning = true;
      print('⚡ FFT Audio processing started');
    } catch (e) {
      _errorController.add('Tuner başlatılamadı: $e');
      throw Exception('Tuner başlatılamadı: $e');
    }
  }

  // ✅ GERÇEK FFT FREQUENCY DETECTION - PERFORMANS OPTİMİZE
  void _processAudioData(List<double> samples) {
    try {
      // 1. BASIC VALIDATION
      if (samples.isEmpty || samples.length < _bufferSize ~/ 2) {
        return;
      }
      
      // 2. RMS CHECK
      double rms = _calculateRMS(samples);
      if (rms < _minValidRms) {
        _controller.add(0.0);
        return;
      }

      // 3. HIZLI FREKANS ANALİZİ
      List<double> result = _simpleFFT(samples);
      double magnitude = result[0];
      double fundamentalFreq = result[1];
      
      if (fundamentalFreq > 0 && magnitude > _minValidRms) {
        // 6. SMOOTHING
        _applySmoothing(fundamentalFreq);
        
        // 7. UI'A GÖNDER
        _controller.add(_lastFrequency);
        
        // 8. SADECE NOTA DEĞİŞİMİNDE LOG
        String note = _frequencyToNote(_lastFrequency);
        if (note != _lastNote) {
          print('🎵 Note: $note (${_lastFrequency.toStringAsFixed(1)} Hz)');
          _lastNote = note;
        }
      } else {
        _controller.add(0.0);
      }

    } catch (e) {
      _controller.add(0.0);
    }
  }

  // ✅ STABİL SMOOTHING (EMA - Exponential Moving Average)
  void _applySmoothing(double newFrequency) {
    const double smoothingFactor = 0.1; // 0.3 → 0.1 (daha stabil)
    
    if (_lastFrequency == 0.0) {
      _lastFrequency = newFrequency;
    } else {
      _lastFrequency = (smoothingFactor * newFrequency) + 
                      ((1 - smoothingFactor) * _lastFrequency);
    }
  }

  // ✅ RMS HESAPLAMA
  double _calculateRMS(List<double> samples) {
    double sum = 0;
    int count = min(samples.length, 1000);
    
    for (int i = 0; i < count; i++) {
      sum += samples[i] * samples[i];
    }
    
    return sqrt(sum / count);
  }

  // ✅ HANN WINDOW UYGULAMA - KALDIRILDI (PERFORMANS İÇİN)
  // List<double> _applyHannWindow(List<double> samples) {
  //   List<double> windowed = List.filled(samples.length, 0.0);
  //   
  //   for (int i = 0; i < samples.length; i++) {
  //     double windowValue = 0.5 * (1 - cos(2 * pi * i / (samples.length - 1)));
  //     windowed[i] = samples[i] * windowValue;
  //   }
  //   
  //   return windowed;
  // }

  // ✅ HIZLI FREKANS ANALİZİ - FFT YERİNE ZERO CROSSING
  List<double> _simpleFFT(List<double> samples) {
    // FFT yerine basit zero crossing analizi - ÇOK DAHA HIZLI
    int zeroCrossings = 0;
    int sampleCount = samples.length;
    
    for (int i = 1; i < sampleCount; i++) {
      if ((samples[i] >= 0 && samples[i - 1] < 0) || 
          (samples[i] < 0 && samples[i - 1] >= 0)) {
        zeroCrossings++;
      }
    }
    
    // Frekans hesaplama: f = (zero_crossings * sample_rate) / (2 * sample_count)
    double frequency = (zeroCrossings * _sampleRate) / (2 * sampleCount);
    
    // Basit magnitude hesaplama (RMS)
    double magnitude = _calculateRMS(samples);
    
    // Tek değer döndür (magnitude)
    return [magnitude, frequency];
  }

  // ✅ TEMEL FREKANS BULMA - KALDIRILDI (ZERO CROSSING KULLANILIYOR)
  // double _findFundamentalFrequency(List<double> magnitudes) {
  //   // Enstrümana özel frekans aralığı - GENİŞLET
  //   double minFreq = 50.0;   // 60.0 → 50.0 (daha düşük)
  //   double maxFreq = 1500.0; // 1000.0 → 1500.0 (daha yüksek)
  //   
  //   if (_currentInstrumentType == 'guitar') {
  //     minFreq = 70.0;   // 80.0 → 70.0 (E2'den daha düşük)
  //     maxFreq = 800.0;  // 350.0 → 800.0 (daha yüksek perdeler)
  //   } else if (_currentInstrumentType == 'baglama') {
  //     minFreq = 80.0;   // 95.0 → 80.0 (daha düşük)
  //     maxFreq = 600.0;  // 450.0 → 600.0 (daha yüksek)
  //   } else if (_currentInstrumentType == 'bass') {
  //     minFreq = 25.0;   // 35.0 → 25.0 (daha düşük)
  //     maxFreq = 200.0;  // 110.0 → 200.0 (daha yüksek)
  //   }
  //   
  //   // Frekans indekslerini hesapla
  //   int minIndex = (minFreq * _bufferSize / _sampleRate).floor();
  //   int maxIndex = (maxFreq * _bufferSize / _sampleRate).ceil();
  //   
  //   // En güçlü piki bul
  //   double maxMagnitude = 0;
  //   int maxIndexFound = 0;
  //   
  //   for (int i = minIndex; i < maxIndex && i < magnitudes.length; i++) {
  //     if (magnitudes[i] > maxMagnitude) {
  //       maxMagnitude = magnitudes[i];
  //       maxIndexFound = i;
  //     }
  //   }
  //   
  //   // Güven eşiği kontrolü - daha düşük
  //   if (maxMagnitude < 0.5) { // 1.0 → 0.5 (daha hassas)
  //     return 0.0;
  //   }
  //   
  //   // Frekansı hesapla
  //   double frequency = maxIndexFound * _sampleRate / _bufferSize;
  //   
  //   return frequency;
  // }

  // ✅ HAM VERİ DÖNÜŞÜMÜ
  List<double> _convertInt16ToFloat32(List<int> int16Data) {
    List<double> floatData = List.filled(int16Data.length, 0.0);
    
    for (int i = 0; i < int16Data.length; i++) {
      // Int16'yı -1.0 ile 1.0 arasında float'a çevir
      floatData[i] = int16Data[i] / 32768.0;
    }
    
    return floatData;
  }

  // ✅ FREQUENCY TO NOTE CONVERSION
  String _frequencyToNote(double frequency) {
    if (frequency <= 0) return '';
    
    try {
      const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
      
      // A4 = 440 Hz, MIDI note 69
      double midiNote = 69 + 12 * log(frequency / 440.0) / log(2);
      int roundedMidi = midiNote.round();
      
      int noteIndex = roundedMidi % 12;
      int octave = (roundedMidi ~/ 12) - 1;
      
      // Note index'i düzelt
      if (noteIndex < 0) noteIndex += 12;
      if (octave < 0) octave = 0;
      
      return '${notes[noteIndex]}$octave';
    } catch (e) {
      return '';
    }
  }

  // ✅ FREQUENCY ANALYSIS (Provider için)
  Map<String, dynamic> analyzeFrequency(double frequency) {
    try {
      if (frequency <= 0 || frequency.isNaN || frequency.isInfinite) {
        return {
          'note': '',
          'noteBase': '',
          'frequency': 0.0,
          'confidence': 0.0,
          'cents': 0.0,
        };
      }
      
      String note = _frequencyToNote(frequency);
      String noteBase = note.replaceAll(RegExp(r'\d+'), '');
      
      // Confidence hesaplama (sinyal netliği - geçici)
      // TODO: FFT analizinden gerçek confidence hesaplanacak
      double confidence = 0.9; // Geçici olarak yüksek confidence
      
      // Cents hesaplama
      double midiNote = 69 + 12 * log(frequency / 440.0) / log(2);
      int roundedMidi = midiNote.round();
      double centOff = (midiNote - roundedMidi) * 100;
      
      return {
        'note': note,
        'noteBase': noteBase,
        'frequency': frequency,
        'confidence': confidence,
        'cents': centOff,
      };
    } catch (e) {
      return {
        'note': '',
        'noteBase': '',
        'frequency': 0.0,
        'confidence': 0.0,
        'cents': 0.0,
      };
    }
  }

  // ✅ CENTS CALCULATION
  double calculateCents(double currentFreq, double targetFreq) {
    try {
      if (currentFreq <= 0 || targetFreq <= 0) return 0.0;
      return 1200 * log(currentFreq / targetFreq) / log(2);
    } catch (e) {
      return 0.0;
    }
  }

  Future<void> stop() async {
    if (!_isRunning) return;
    
    try {
      await _audioSubscription?.cancel();
      await _audioRecorder.stop();
      
      _isRunning = false;
      _recentFreqs.clear();
      _lastFrequency = 0.0;
      _lastNote = '';
      
      print('⚡ FFT TunerService stopped');
    } catch (e) {
      _errorController.add('Tuner durdurulamadı: $e');
    }
  }

  void setInstrumentType(String instrumentType) {
    try {
      _currentInstrumentType = instrumentType;
      print('⚡ Instrument changed to $instrumentType');
    } catch (e) {
      print('setInstrumentType error: $e');
    }
  }

  void dispose() {
    try {
      stop();
      _controller.close();
      _errorController.close();
      print('⚡ FFT TunerService disposed');
    } catch (e) {
      print('Dispose error: $e');
    }
  }

  // DEBUG METHODS
  void printLockStatus() {
    print('FFT Status: LastFreq=${_lastFrequency.toStringAsFixed(1)}, LastNote=$_lastNote');
  }
} 

 

 