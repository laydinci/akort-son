import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import '../models/instrument.dart';
import '../services/tuner_service.dart';

enum TuningStatus {
  perfect,
  close,
  far,
  unknown,
  wrong,
}

enum NoteDisplayMode {
  english,
  turkish,
  both,
}

class TunerProvider extends ChangeNotifier {
  final TunerService _tunerService;
  StreamSubscription<double>? _pitchSubscription;
  StreamSubscription<String>? _errorSubscription;

  Instrument _currentInstrument;
  Tuning _currentTuning;
  int _currentStringIndex = 0;
  double _currentFrequency = 0.0;
  String? _error;
  bool _isListening = false;
  TuningStatus _tuningStatus = TuningStatus.unknown;
  String _currentNote = '';
  double _centDifference = 0.0;
  Color _statusColor = Colors.white24;
  String _statusText = 'Ses Bekleniyor';
  double _centSensitivity = 10.0;
  NoteDisplayMode _noteDisplayMode = NoteDisplayMode.english;
  
  // PROFESSIONAL STABILITY - SIMPLIFIED (Service handles main logic)
  String _lastStableNote = '';
  double _lastStableFrequency = 0.0;
  int _stableUpdateCounter = 0;
  static const int _uiUpdateThrottle = 2; // Sadece UI için hafif throttling

  static const double _fineInTuneCentsThreshold = 5.0;

  int _selectedStringIndex = 0;
  int get selectedStringIndex => _selectedStringIndex;
  double get centSensitivity => _centSensitivity;
  NoteDisplayMode get noteDisplayMode => _noteDisplayMode;

  TunerProvider(TunerService tunerService) : 
    _tunerService = tunerService,
    _currentInstrument = Instrument.all.first,
    _currentTuning = Instrument.all.first.tunings.first {
    _initialize();
    _setupErrorListener();
    print('Professional TunerProvider initialized');
  }

  Future<void> _initialize() async {
    try {
      await _tunerService.initialize();
      _error = null;
    } catch (e) {
      _error = 'Tuner başlatılamadı: $e';
      notifyListeners();
    }
  }

  void _setupErrorListener() {
    _errorSubscription = _tunerService.onError.listen((error) {
      _error = error;
      notifyListeners();
    });
  }

  // Getter'lar
  Instrument get currentInstrument => _currentInstrument;
  Tuning get currentTuning => _currentTuning;
  int get currentStringIndex => _currentStringIndex;
  double get currentFrequency => _currentFrequency;
  double get targetFrequency => _currentTuning.frequencies[_currentStringIndex];
  bool get isListening => _isListening;
  TuningStatus get tuningStatus => _tuningStatus;
  String? get error => _error;
  bool get hasError => _error != null;
  String get currentNote => _currentNote;
  double get centDifference => _centDifference;
  Color get statusColor => _statusColor;
  String get statusText => _statusText;

  // ✅ NULL SAFE GETTERS
  double get safeCurrentFrequency => _currentFrequency;
  double get safeTargetFrequency {
    try {
      if (_currentStringIndex < _currentTuning.frequencies.length) {
        return _currentTuning.frequencies[_currentStringIndex];
      }
      return 0.0;
    } catch (e) {
      return 0.0;
    }
  }
  
  double get safeCentDifference => _centDifference;
  String get safeCurrentNote => _currentNote;
  String get safeStatusText => _statusText;
  Color get safeStatusColor => _statusColor;
  
  double get safeTuningOffset {
    try {
      if (safeCurrentFrequency <= 0 || safeTargetFrequency <= 0) return 0.0;
      return _tunerService.calculateCents(safeCurrentFrequency, safeTargetFrequency);
    } catch (e) {
      return 0.0;
    }
  }
  
  bool get isDataReady {
    return _currentFrequency > 0 &&
           _currentNote.isNotEmpty &&
           _statusText.isNotEmpty;
  }

  double get tuningOffset {
    if (_currentFrequency <= 0) return 0;
    return _tunerService.calculateCents(_currentFrequency, targetFrequency);
  }

  bool get isPreciselyInTune => tuningOffset.abs() <= _fineInTuneCentsThreshold;

  void setNoteDisplayMode(NoteDisplayMode mode) {
    _noteDisplayMode = mode;
    notifyListeners();
  }

  String get formattedCurrentNote {
    if (_currentNote.isEmpty) return '';
    
    switch (_noteDisplayMode) {
      case NoteDisplayMode.english:
        return _currentNote; // C4, G3 gibi oktav ile
      case NoteDisplayMode.turkish:
        return _convertToTurkishWithOctave(_currentNote);
      case NoteDisplayMode.both:
        String turkish = _convertToTurkishWithOctave(_currentNote);
        return '$_currentNote/$turkish';
    }
  }

  List<String> get formattedStringNotes {
    return _currentTuning.notes.map((note) {
      switch (_noteDisplayMode) {
        case NoteDisplayMode.english:
          return note;
        case NoteDisplayMode.turkish:
          return _convertToTurkish(note);
        case NoteDisplayMode.both:
          return '$note/${_convertToTurkish(note)}';
      }
    }).toList();
  }

  String get formattedTargetNote {
    final targetNote = _currentTuning.notes[_currentStringIndex];
    switch (_noteDisplayMode) {
      case NoteDisplayMode.english:
        return targetNote;
      case NoteDisplayMode.turkish:
        return _convertToTurkish(targetNote);
      case NoteDisplayMode.both:
        return '$targetNote/${_convertToTurkish(targetNote)}';
    }
  }

  void clearError() {
    _error = null;
    notifyListeners();
  }

  void startTuning() {
    startListening();
  }

  void setInstrument(Instrument instrument) {
    _currentInstrument = instrument;
    _currentTuning = instrument.tunings.first;
    _currentStringIndex = 0;
    
    // ✅ ENSTRÜMAN TİPİNİ SERVİCE'E BİLDİR
    String instrumentType = _determineInstrumentType(instrument);
    _tunerService.setInstrumentType(instrumentType);
    
    _resetTunerState();
    notifyListeners();
  }

  // ENSTRÜMAN TİPİ BELİRLEME
  String _determineInstrumentType(Instrument instrument) {
    String instrumentName = instrument.name.toLowerCase();
    
    if (instrumentName.contains('guitar') || instrumentName.contains('gitar')) {
      return 'guitar';
    } else if (instrumentName.contains('baglama') || instrumentName.contains('bağlama')) {
      return 'baglama';
    } else if (instrumentName.contains('bass') || instrumentName.contains('bas')) {
      return 'bass';
    } else if (instrumentName.contains('ukulele')) {
      return 'ukulele';
    } else {
      return 'guitar'; // Default
    }
  }

  void setTuning(Tuning tuning) {
    _currentTuning = tuning;
    _currentStringIndex = 0;
    _resetTunerState();
    notifyListeners();
  }

  void _resetTunerState() {
    _lastStableNote = '';
    _lastStableFrequency = 0.0;
    _stableUpdateCounter = 0;
    _currentNote = '';
    _centDifference = 0.0;
    _tuningStatus = TuningStatus.unknown;
    _statusText = 'Ses Bekleniyor';
    _statusColor = Colors.white24;
  }

  void setCentSensitivity(double sensitivity) {
    _centSensitivity = sensitivity;
    if (_currentFrequency > 0) {
      _updateTuningStatus(_currentFrequency);
    }
    notifyListeners();
  }

  Color _getTuningColor(double cents) {
    final absCents = cents.abs();
    
    // DAHA HASSAS RENK SİSTEMİ
    if (absCents <= 3.0) return Colors.green;          // Mükemmel
    if (absCents <= 8.0) return Colors.lightGreen;     // Çok iyi
    if (absCents <= 15.0) return Colors.yellow;        // İyi
    if (absCents <= 25.0) return Colors.orange;        // Orta
    if (absCents <= 35.0) return Colors.deepOrange;    // Kötü
    return Colors.red;                                  // Çok kötü
  }

  void _updateTuningStatus(double frequency) {
    if (frequency <= 0 || frequency.isNaN || frequency.isInfinite) {
      return;
    }

    final targetFreq = _currentTuning.frequencies[_currentStringIndex];
    final targetNote = _currentTuning.notes[_currentStringIndex];
    
    // PROFESSIONAL ANALYSIS - Service handles locking
    final analysis = _tunerService.analyzeFrequency(frequency);
    final currentNote = (analysis['note'] as String?) ?? '';
    final confidence = (analysis['confidence'] as double?) ?? 0.0;
    final centsOff = (analysis['cents'] as double?) ?? 0.0;
    
    if (currentNote.isEmpty || confidence < 0.05) { // 0.10 → 0.05 (çok daha hassas)
      return;
    }
    
    // ✅ DOĞRU NOTE COMPARISON - OKTAV AWARE
    String currentNoteBase = currentNote.replaceAll(RegExp(r'\d+'), ''); // C4 → C
    String targetNoteBase = targetNote.replaceAll(RegExp(r'\d+'), '');   // C → C
    
    double cents;
    if (currentNoteBase == targetNoteBase) {
      // SAME NOTE BASE - Use service's calculated cents
      cents = centsOff;
    } else {
      // DIFFERENT NOTE - Calculate note distance in cents
      final noteDistance = _calculateNoteDistance(currentNoteBase, targetNoteBase);
      cents = noteDistance * 100.0;
      
      // Limit extreme values
      if (cents.abs() > 50) cents = cents.sign * 50;
    }
    
    _centDifference = cents;
    _statusColor = _getTuningColor(cents);

    // STATUS DETERMINATION - Based on target string
    final sensitivity = _centSensitivity;
    if (currentNoteBase != targetNoteBase) {
      _tuningStatus = TuningStatus.wrong;
      _statusText = 'Yanlış Nota: $currentNoteBase → $targetNoteBase';
    } else if (cents.abs() <= sensitivity * 0.5) {
      _tuningStatus = TuningStatus.perfect;
      _statusText = 'Mükemmel Akort';
    } else if (cents.abs() <= sensitivity) {
      _tuningStatus = TuningStatus.close;
      _statusText = cents > 0 ? 'Teli Gevşet' : 'Teli Sık';
    } else {
      _tuningStatus = TuningStatus.far;
      _statusText = cents > 0 ? 'Çok Gergin' : 'Çok Gevşek';
    }
  }

  int _calculateNoteDistance(String note1, String note2) {
    if (note1.isEmpty || note2.isEmpty) {
      return 0;
    }

    const noteValues = {
      'C': 0, 'C#': 1, 'D': 2, 'Eb': 3, 'E': 4, 'F': 5,
      'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'Bb': 10, 'B': 11
    };
    
    final value1 = noteValues[note1] ?? 0;
    final value2 = noteValues[note2] ?? 0;
    
    int distance = value1 - value2;
    
    if (distance > 6) distance -= 12;
    if (distance < -6) distance += 12;
    
    return distance;
  }

  // ✅ YENİ FFT TABANLI FREQUENCY PROCESSING - PERFORMANS OPTİMİZE
  void _processFrequency(double frequency) {
    if (!_isFrequencyValid(frequency)) {
      return; // Geçersiz frekans - işleme
    }
    
    _currentFrequency = frequency;
    
    // GET NOTE FROM FFT ANALYSIS
    final analysis = _tunerService.analyzeFrequency(frequency);
    String detectedNote = (analysis['note'] as String?) ?? '';
    final confidence = (analysis['confidence'] as double?) ?? 0.0;
    
    // ✅ FFT CONFIDENCE THRESHOLD - OPTİMİZE
    if (detectedNote.isEmpty || confidence < 0.05) { // 0.1 → 0.05 (daha hassas)
      // Nota boşsa bile frekansı güncelle
      _currentFrequency = frequency;
      if (_currentStringIndex < _currentTuning.frequencies.length) {
        _updateTuningStatus(frequency);
      }
      _throttledNotifyListeners();
      return;
    }
    
    // HIGH CONFIDENCE - UPDATE NOTE (BASİTLEŞTİRİLDİ)
    _currentNote = detectedNote;
    _lastStableNote = detectedNote;
    
    // DEBUG: Nota güncellemesi
    print('🎵 PROVIDER: Note updated to $detectedNote (confidence: ${confidence.toStringAsFixed(2)})');
    
    // FFT FREQUENCY SMOOTHING - OPTİMİZE EDİLDİ
    if (_lastStableFrequency > 0) {
      double alpha = confidence > 0.8 ? 0.7 : 0.5; // FFT için daha hızlı adaptasyon
      _lastStableFrequency = (_lastStableFrequency * alpha) + (frequency * (1 - alpha));
    } else {
      _lastStableFrequency = frequency;
    }
    
    // UPDATE TUNING STATUS - FFT İÇİN İYİLEŞTİRİLDİ
    if (_currentStringIndex < _currentTuning.frequencies.length) {
      _updateTuningStatus(_lastStableFrequency);
    }
    
    // STATUS GÜNCELLEMESİ - FFT İÇİN OPTİMİZE
    if (frequency > 0 && confidence > 0.05) {
      _statusText = 'Ses Algılanıyor';
      _statusColor = Colors.green;
    } else {
      _statusText = 'Ses Bekleniyor';
      _statusColor = Colors.white24;
    }
    
    _throttledNotifyListeners();
  }

  void setCurrentString(int index) {
    if (index >= 0 && index < _currentTuning.notes.length) {
      _currentStringIndex = index;
      _resetTunerState(); // Reset state when changing strings
      notifyListeners();
    }
  }

  void tryMoveToNextString() {
    if (isPreciselyInTune && _currentStringIndex < _currentTuning.notes.length - 1) {
      setCurrentString(_currentStringIndex + 1);
    }
  }

  Future<void> startListening() async {
    if (!_isListening) {
      try {
        _statusText = 'Başlatılıyor...';
        _statusColor = Colors.orange;
        notifyListeners();

        await _tunerService.start();
        _isListening = true;
        _statusText = 'Ses Bekleniyor';
        _statusColor = Colors.white24;
        notifyListeners();

        _errorSubscription?.cancel();
        _errorSubscription = _tunerService.onError.listen((error) {
          _error = error;
          _statusText = 'Hata: $error';
          _statusColor = Colors.red;
          _isListening = false;
          notifyListeners();
        });

        _pitchSubscription?.cancel();
        _pitchSubscription = _tunerService.onPitch.listen(_processFrequency);

        print('🎵 FFT TunerProvider listening started');
      } catch (e) {
        _error = e.toString();
        _statusText = 'Hata: $_error';
        _statusColor = Colors.red;
        _isListening = false;
        notifyListeners();
      }
    }
  }

  Future<void> stopListening() async {
    if (_isListening) {
      try {
        await _tunerService.stop();
        _isListening = false;
        _statusText = 'Durduruldu';
        _statusColor = Colors.white24;
        _currentFrequency = 0.0;
        _currentNote = '';
        _centDifference = 0.0;
        
        _resetTunerState();
        
        notifyListeners();
        print('🎵 FFT TunerProvider stopped');
      } catch (e) {
        _error = e.toString();
        _statusText = 'Hata: $_error';
        _statusColor = Colors.red;
        notifyListeners();
      }
    }
  }

  void setStringIndex(int index) {
    _currentStringIndex = index;
    _resetTunerState();
    notifyListeners();
  }

  @override
  void dispose() {
    // CLEANUP DEBUG
    print('PROVIDER: Disposing - Final state check');
    print('  Final Note: $_currentNote');
    print('  Final Frequency: ${_currentFrequency.toStringAsFixed(1)} Hz');
    print('  Total UI Updates: ${_lastUIUpdate?.toString() ?? 'None'}');
    
    stopListening();
    _pitchSubscription?.cancel();
    _errorSubscription?.cancel();
    _tunerService.dispose();
    super.dispose();
    print('🎵 FFT TunerProvider disposed');
  }

  // Diğer yardımcı metodlar...
  List<Instrument> get instruments => Instrument.all;

  void selectString(int index) {
    if (index >= 0 && index < currentTuning.notes.length) {
      _selectedStringIndex = index;
      notifyListeners();
    }
  }

  void setSelectedString(int index) {
    _selectedStringIndex = index;
    _currentStringIndex = index;
    _resetTunerState();
    notifyListeners();
  }

  Future<void> toggleListening() async {
    try {
      if (_isListening) {
        await _tunerService.stop();
        _pitchSubscription?.cancel();
        _isListening = false;
      } else {
        await _tunerService.start();
        _pitchSubscription = _tunerService.onPitch.listen(_processFrequency);
        _isListening = true;
      }
      notifyListeners();
    } catch (e) {
      _error = e.toString();
      notifyListeners();
    }
  }

  // YARDIMCI METHOD - TÜRKÇE NOTA DÖNÜŞÜMÜ
  String _convertToTurkish(String englishNote) {
    const noteConversion = {
      'C': 'Do', 'C#': 'Do#', 'D': 'Re', 'Eb': 'Mib', 'E': 'Mi',
      'F': 'Fa', 'F#': 'Fa#', 'G': 'Sol', 'G#': 'Sol#', 'A': 'La',
      'Bb': 'Sib', 'B': 'Si'
    };
    
    String noteWithoutOctave = englishNote.replaceAll(RegExp(r'\d+'), '');
    String octave = englishNote.replaceAll(RegExp(r'[A-Za-z#b]'), '');
    
    return (noteConversion[noteWithoutOctave] ?? noteWithoutOctave) + octave;
  }

  // OKTAVLI TÜRKÇE DÖNÜŞÜM
  String _convertToTurkishWithOctave(String englishNote) {
    if (englishNote.isEmpty) return englishNote;
    
    // NOTA VE OKTAV AYIR
    RegExp noteRegex = RegExp(r'^([A-Gb#]+)(\d*)$');
    Match? match = noteRegex.firstMatch(englishNote);
    
    if (match == null) return englishNote;
    
    String noteBase = match.group(1)!;
    String octave = match.group(2) ?? '';
    
    const noteConversion = {
      'C': 'Do', 'C#': 'Do#', 'D': 'Re', 'Eb': 'Mib', 'E': 'Mi',
      'F': 'Fa', 'F#': 'Fa#', 'G': 'Sol', 'G#': 'Sol#', 'A': 'La',
      'Bb': 'Sib', 'B': 'Si'
    };
    
    String turkishNote = noteConversion[noteBase] ?? noteBase;
    return '$turkishNote$octave'; // Do4, Sol3 gibi
  }

  // OKTAV BİLGİSİ GETTER'I
  int get currentNoteOctave {
    if (_currentNote.isEmpty) return 0;
    
    RegExp octaveRegex = RegExp(r'(\d+)$');
    Match? match = octaveRegex.firstMatch(_currentNote);
    
    return match != null ? int.parse(match.group(1)!) : 0;
  }

  // FREKANS'TAN OKTAV HESAPLAMA
  int _calculateOctaveFromFrequency(double frequency) {
    if (frequency <= 0) return 0;
    
    double midiNoteNumber = 69 + 12 * log(frequency / 440.0) / log(2);
    int octaveNumber = (midiNoteNumber.round() ~/ 12) - 1;
    
    return octaveNumber;
  }

  // STRING NOTES'DA OKTAV BİLGİSİ İLE BİRLİKTE GÖSTER
  List<String> get formattedStringNotesWithOctave {
    return _currentTuning.notes.asMap().entries.map((entry) {
      int index = entry.key;
      String note = entry.value;
      
      // FREKANS'TAN OKTAV HESAPLA
      double freq = _currentTuning.frequencies[index];
      int octave = _calculateOctaveFromFrequency(freq);
      
      String noteWithOctave = note.contains(RegExp(r'\d+')) ? note : '$note$octave';
      
      switch (_noteDisplayMode) {
        case NoteDisplayMode.english:
          return noteWithOctave;
        case NoteDisplayMode.turkish:
          return _convertToTurkishWithOctave(noteWithOctave);
        case NoteDisplayMode.both:
          String turkish = _convertToTurkishWithOctave(noteWithOctave);
          return '$noteWithOctave/$turkish';
      }
    }).toList();
  }

  // TARGET NOTE'U OKTAV İLE BİRLİKTE GÖSTER
  String get formattedTargetNoteWithOctave {
    final targetNote = _currentTuning.notes[_currentStringIndex];
    final targetFreq = _currentTuning.frequencies[_currentStringIndex];
    
    // OKTAV HESAPLA
    int octave = _calculateOctaveFromFrequency(targetFreq);
    String noteWithOctave = targetNote.contains(RegExp(r'\d+')) ? targetNote : '$targetNote$octave';
    
    switch (_noteDisplayMode) {
      case NoteDisplayMode.english:
        return noteWithOctave;
      case NoteDisplayMode.turkish:
        return _convertToTurkishWithOctave(noteWithOctave);
      case NoteDisplayMode.both:
        String turkish = _convertToTurkishWithOctave(noteWithOctave);
        return '$noteWithOctave/$turkish';
    }
  }

  // ✅ FFT FREQUENCY VALIDATION - ENSTRÜMANA ÖZEL - OPTİMİZE EDİLDİ
  bool _isFrequencyValid(double frequency) {
    // NaN/Infinite CHECK
    if (frequency.isNaN || frequency.isInfinite) return false;
    
    // Enstrümana özel frekans aralığı - FFT İÇİN GENİŞLETİLDİ
    double minFreq = 50.0;   // 60.0 → 50.0 (daha düşük)
    double maxFreq = 1500.0; // 1000.0 → 1500.0 (daha yüksek)
    
    String instrumentType = _determineInstrumentType(_currentInstrument);
    if (instrumentType == 'guitar') {
      minFreq = 70.0;   // 75.0 → 70.0 (daha düşük)
      maxFreq = 800.0;  // 400.0 → 800.0 (daha yüksek)
    } else if (instrumentType == 'baglama') {
      minFreq = 80.0;   // 90.0 → 80.0 (daha düşük)
      maxFreq = 600.0;  // 500.0 → 600.0 (daha yüksek)
    } else if (instrumentType == 'bass') {
      minFreq = 25.0;   // 30.0 → 25.0 (daha düşük)
      maxFreq = 200.0;  // 120.0 → 200.0 (daha yüksek)
    }
    
    if (frequency < minFreq || frequency > maxFreq) return false;
    
    // FFT SUDDEN JUMP CHECK - DAHA HASSAS
    if (_lastStableFrequency > 0) {
      double ratio = frequency / _lastStableFrequency;
      if (ratio > 2.5 || ratio < 0.4) { // 3.0 → 2.5, 0.33 → 0.4 (FFT için optimize)
        print('🎵 FFT PROVIDER: Frequency jump detected: ${_lastStableFrequency.toStringAsFixed(1)} → ${frequency.toStringAsFixed(1)}');
        return false;
      }
    }
    
    return true;
  }

  // PERFORMANCE OPTİMİZASYONU - UPDATE THROTTLING
  DateTime? _lastUIUpdate;
  static const Duration _minUIUpdateInterval = Duration(milliseconds: 50); // 20 FPS (geri alındı)

  void _throttledNotifyListeners() {
    DateTime now = DateTime.now();
    
    if (_lastUIUpdate == null || 
        now.difference(_lastUIUpdate!) >= _minUIUpdateInterval) {
      notifyListeners();
      _lastUIUpdate = now;
    }
  }

  // DEBUG METHOD
  void debugPrintStatus() {
    print('Provider Status: Note=$_currentNote, Freq=${_currentFrequency.toStringAsFixed(1)}, Cents=${_centDifference.toStringAsFixed(1)}');
    _tunerService.printLockStatus();
  }

  // PROVIDER DURUMU KONTROLÜ
  void validateProviderState() {
    print('=== PROVIDER STATE VALIDATION ===');
    print('Current Note: $_currentNote');
    print('Target Note: ${_currentTuning.notes[_currentStringIndex]}');
    print('Current Frequency: ${_currentFrequency.toStringAsFixed(1)} Hz');
    print('Target Frequency: ${targetFrequency.toStringAsFixed(1)} Hz');
    print('Cent Difference: ${_centDifference.toStringAsFixed(1)}');
    print('Tuning Status: $_tuningStatus');
    print('Confidence Threshold: 0.25');
    print('Note Display Mode: $_noteDisplayMode');
    print('==================================');
  }

  // UI RESPONSE TEST
  void testUIResponse() {
    print('Testing UI responsiveness...');
    for (int i = 0; i < 5; i++) {
      Future.delayed(Duration(milliseconds: i * 100), () {
        print('UI Update $i');
        _throttledNotifyListeners();
      });
    }
  }

  // COMPATIBILITY FIX - ESKI METHODLAR İÇİN - REMOVED DUPLICATE
} 