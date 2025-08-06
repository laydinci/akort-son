import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/instrument.dart';
import '../utils/note_utils.dart';
import '../services/tuner_service.dart';

enum TuningStatus { perfect, close, far, unknown, wrong }
enum NoteDisplayMode { english, turkish, both }

class TunerProvider extends ChangeNotifier {
  final TunerService _tunerService;
  StreamSubscription<PitchAnalysisResult>? _pitchSubscription;
  StreamSubscription<String>? _errorSubscription;

  // --- Genel State ---
  Instrument _currentInstrument;
  Tuning _currentTuning;
  int _currentStringIndex = 0;
  String? _error;
  bool _isListening = false;
  NoteDisplayMode _noteDisplayMode = NoteDisplayMode.english;

  // --- Akort Modu State ---
  bool _isChromaticMode = true;

  // --- Anlık Akort Bilgileri ---
  double _currentFrequency = 0.0;
  String _currentNote = '';
  double _centDifference = 0.0;
  TuningStatus _tuningStatus = TuningStatus.unknown;
  
  // --- UI için State ---
  Color _statusColor = Colors.grey.shade800;
  String _statusText = 'Başlamak için Başlat\'a basın';
  double _centSensitivity = 10.0;
  double _tolerance = 2.0; // Yeni: Yeşil tolerans ayarı (0-10 cent)
  
  // --- Akort Kilitleme State ---
  bool _isStringTuned = false;
  List<bool> _tunedStrings = [];

  // --- Getter'lar ---
  Instrument get currentInstrument => _currentInstrument;
  Tuning get currentTuning => _currentTuning;
  int get currentStringIndex => _currentStringIndex;
  double get currentFrequency => _currentFrequency;
  bool get isListening => _isListening;
  String get currentNote => _currentNote;
  double get centDifference => _centDifference;
  TuningStatus get tuningStatus => _tuningStatus;
  Color get statusColor => _statusColor;
  String get statusText => _statusText;
  String? get error => _error;
  NoteDisplayMode get noteDisplayMode => _noteDisplayMode;
  bool get isChromaticMode => _isChromaticMode;
  double get centSensitivity => _centSensitivity;
  double get tolerance => _tolerance; // Yeni: Tolerans getter'ı
  List<Instrument> get instruments => Instrument.all;
  
  // --- Akort Kilitleme Getter'ları ---
  bool get isStringTuned => _isStringTuned;
  List<bool> get tunedStrings => _tunedStrings;
  
  void startTuning() => startListening();
  void setCentSensitivity(double sensitivity) {
    _centSensitivity = sensitivity;
    _saveSettings();
    notifyListeners();
  }
  
  void setTolerance(double tolerance) {
    _tolerance = tolerance;
    _saveSettings();
    notifyListeners();
  }
  
  void setCurrentString(int index) => setStringIndex(index);
  
  String get formattedCurrentNote {
    if (_currentNote.isEmpty) return '';
    
    // NoteDisplayMode'a göre formatlama yapalım
    switch (_noteDisplayMode) {
      case NoteDisplayMode.english:
        return _currentNote;
      case NoteDisplayMode.turkish:
        return NoteUtils.toTurkish(_currentNote);
      case NoteDisplayMode.both:
        final turkishNote = NoteUtils.toTurkish(_currentNote);
        return '$_currentNote / $turkishNote';
    }
  }
  
  List<String> get formattedStringNotes {
    return _currentTuning.notes.map((note) {
      if (note.isEmpty) return '';
      switch (_noteDisplayMode) {
        case NoteDisplayMode.english:
          return note;
        case NoteDisplayMode.turkish:
          return NoteUtils.toTurkish(note);
        case NoteDisplayMode.both:
          final turkishNote = NoteUtils.toTurkish(note);
          return '$note / $turkishNote';
      }
    }).toList();
  }

  double get targetFrequency {
    if (_isChromaticMode || _currentStringIndex >= _currentTuning.notes.length) {
      return 0.0;
    }
    return _currentTuning.frequencies[_currentStringIndex];
  }

  TunerProvider(TunerService tunerService)
      : _tunerService = tunerService,
        _currentInstrument = Instrument.all.first,
        _currentTuning = Instrument.all.first.tunings.first {
    _tunerService.initialize();
    _errorSubscription = _tunerService.onError.listen((err) {
      _error = err;
      _statusText = 'Hata: $_error';
      notifyListeners();
    });
    // Uygulama başladığında ayarları yükle
    _loadSettings();
  }

  // --- KONTROL METOTLARI ---

  void setInstrument(Instrument instrument) {
    _currentInstrument = instrument;
    setTuning(instrument.tunings.first);
    _saveSettings();
  }

  void setTuning(Tuning tuning) {
    _currentTuning = tuning;
    _currentStringIndex = 0;
    _tunedStrings = List.filled(tuning.notes.length, false);
    _resetTuningState();
    _saveSettings();
    notifyListeners();
  }

  void setStringIndex(int index) {
    if (index >= 0 && index < _currentTuning.notes.length) {
      _currentStringIndex = index;
      _resetTuningState();
      notifyListeners();
    }
  }

  void setChromaticMode(bool isChromatic) {
    _isChromaticMode = isChromatic;
    _resetTuningState();
    notifyListeners();
  }
  
  void setNoteDisplayMode(NoteDisplayMode mode) {
      _noteDisplayMode = mode;
      _saveSettings();
      notifyListeners();
  }
  
  // --- Akort Kilitleme Metodları ---
  
  // Mevcut teli "akortlu" olarak işaretle
  void markCurrentStringAsTuned() {
    if (_currentStringIndex < _tunedStrings.length) {
      _tunedStrings[_currentStringIndex] = true;
      
      // Otomatik olarak sonraki tele geç
      if (_currentStringIndex < _currentTuning.notes.length - 1) {
        setStringIndex(_currentStringIndex + 1);
      }
      
      notifyListeners();
    }
  }
  
  // Akort durumunu kontrol et ve otomatik işaretle
  void _checkAutoTuning() {
    // Bağlama için otomatik işaretleme
    const baglamaTypes = [
      InstrumentType.baglama,
      InstrumentType.shortNeckBaglama,
      InstrumentType.longNeckBaglama,
    ];
    
    final bool isBaglama = baglamaTypes.contains(_currentInstrument.type);
    
    if (isBaglama && !_isChromaticMode) {
      // Eğer 5 saniye boyunca 10 cent içindeyse otomatik işaretle
      if (_tuningStatus == TuningStatus.perfect || 
          (_tuningStatus == TuningStatus.close && _centDifference.abs() <= 10)) {
        // Burada bir timer kullanabilirsiniz
        _isStringTuned = true;
      }
    }
  }

  Future<void> toggleListening() async {
    if (_isListening) {
      await stopListening();
    } else {
      await startListening();
    }
  }

  Future<void> startListening() async {
    if (_isListening) return;
    try {
      await _tunerService.start();
      _pitchSubscription = _tunerService.onPitch.listen(_processPitchAnalysis);
      _isListening = true;
      _statusText = 'Ses Bekleniyor...';
      _statusColor = Colors.grey.shade800;
    } catch (e) {
      _error = e.toString();
      _statusText = 'Hata: $_error';
    }
    notifyListeners();
  }

  Future<void> stopListening() async {
    if (!_isListening) return;
    await _tunerService.stop();
    await _pitchSubscription?.cancel();
    _isListening = false;
    _resetTuningState();
    _statusText = 'Durduruldu';
    notifyListeners();
  }

  // --- ANA AKORT MANTIĞI (LOGLAMALI VERSİYON) ---

  void _processPitchAnalysis(PitchAnalysisResult result) {
    if (result.confidence < 0.75) return;

    final frequency = result.pitch;

    if (!_isChromaticMode && !_currentInstrument.isFrequencyPlayable(frequency, marginPercent: 50.0)) {
      return;
    }

    _currentFrequency = frequency;
    _currentNote = NoteUtils.frequencyToNote(frequency);

    // ---- LOGLAMA VE HESAPLAMA ----
    double targetFreq = 0.0;
    String targetNoteName = '';

    if (_isChromaticMode) {
      targetNoteName = _currentNote;
      targetFreq = Tuning.noteToFrequency(targetNoteName);
    } else {
      if (_currentStringIndex < _currentTuning.notes.length) {
        targetNoteName = _currentTuning.notes[_currentStringIndex];
        targetFreq = _currentTuning.frequencies[_currentStringIndex];
      }
    }
    
    print("--- CENT HESAPLAMA DETAYLARI (ÖNCE) ---");
    print("MOD: ${_isChromaticMode ? 'Kromatik' : 'Manuel'}");
    print("GELEN SES: ${_currentFrequency.toStringAsFixed(2)} Hz (Nota: $_currentNote)");
    print("İLK HEDEF: ${targetFreq.toStringAsFixed(2)} Hz (Nota: $targetNoteName)");
    print("Kromatik Mod: $_isChromaticMode"); // DEBUG: Kromatik mod kontrolü
    print("Seçili Tel İndeksi: $_currentStringIndex"); // DEBUG: Seçili tel indeksi
    print("Toplam Tel Sayısı: ${_currentTuning.notes.length}"); // DEBUG: Toplam tel sayısı
    
    // ---- BİTTİ ----

    if (_isChromaticMode) {
      _updateChromaticStatus();
    } else {
      _updateManualStatus();
    }
    
    notifyListeners();
  }

  void _updateChromaticStatus() {
    final targetFreq = Tuning.noteToFrequency(_currentNote);
    if (targetFreq <= 0) return;

    _centDifference = Instrument.calculateCents(_currentFrequency, targetFreq);
    _statusColor = _getTuningColor(_centDifference);
    _tuningStatus = _getTuningStatusFromCents(_centDifference);
    _statusText = 'Akort Durumu'; 
  }

  void _updateManualStatus() {
    final targetNoteName = _currentTuning.notes[_currentStringIndex];
    if (targetNoteName.isEmpty) return;

    final targetNoteBase = targetNoteName.replaceAll(RegExp(r'\d+'), '');
    final detectedNoteBase = _currentNote.replaceAll(RegExp(r'\d+'), '');

    // DEBUG LOG'LARI
    print("===== MANUEL MOD DEBUG =====");
    print("Seçili Tel: ${_currentStringIndex + 1} - Hedef Nota: $targetNoteName");
    print("Hedef Nota Tabanı: $targetNoteBase");
    print("Algılanan Nota: $_currentNote");
    print("Algılanan Nota Tabanı: $detectedNoteBase");
    print("Karşılaştırma: $detectedNoteBase == $targetNoteBase ?");
    print("=============================");

    // Eğer algılanan nota, hedeflenen notayla (oktavsız) aynıysa...
    if (detectedNoteBase == targetNoteBase) {
      print(">>> DOĞRU TEL - Yeşil olmalı");
      
      // --- AKILLI OKTAV MANTIĞI BURADA ÇALIŞIR ---
      double smartTargetFreq = 0.0;
      double minDifference = double.infinity;

      for (int octave = 0; octave <= 8; octave++) {
        final potentialTargetFreq = Tuning.noteToFrequency('$targetNoteBase$octave');
        if (potentialTargetFreq <= 0) continue;

        final difference = (_currentFrequency - potentialTargetFreq).abs();
        if (difference < minDifference) {
          minDifference = difference;
          smartTargetFreq = potentialTargetFreq;
        }
      }
      
      if (smartTargetFreq > 0) {
        _centDifference = Instrument.calculateCents(_currentFrequency, smartTargetFreq);
      } else {
        _centDifference = 0.0;
      }
      
      _statusColor = _getTuningColor(_centDifference);
      _tuningStatus = _getTuningStatusFromCents(_centDifference);
      _statusText = _getStatusTextFromCents(_centDifference);

    } else {
      print(">>> YANLIŞ TEL - Kırmızı olmalı");
      
      // --- "YANLIŞ TEL" DURUMU BURADA ELE ALINIR ---
      _tuningStatus = TuningStatus.wrong;
      _statusText = 'Yanlış Tel ($detectedNoteBase)';
      
      // Göstergeyi ortada sabitle
      _centDifference = 0.0; 
      
      // Rengi KIRMIZI yap
      _statusColor = const Color(0xFFF44336); // Kırmızı
    }
    
    print("Final Durum: $_tuningStatus, Renk: $_statusColor");
  }

  // --- YARDIMCI METOTLAR ---

  Color _getTuningColor(double cents) {
    final absCents = cents.abs();
    if (absCents <= _tolerance) return const Color(0xFF4CAF50); // Yeşil
    if (absCents <= _getYellowRange()) return const Color(0xFFFFC107); // Sarı
    return const Color(0xFFF44336); // Kırmızı
  }
  
  // Yeni: Sarı aralığın üst sınırını hesapla
  double _getYellowRange() {
    // Tolerans 0-10 arasında, sarı aralık da buna göre ayarlanır
    if (_tolerance <= 2) return 8.0;      // 0-2 cent: sarı 8'e kadar
    if (_tolerance <= 3) return 9.0;      // 3 cent: sarı 9'a kadar
    if (_tolerance <= 4) return 10.0;     // 4 cent: sarı 10'a kadar
    if (_tolerance <= 5) return 11.0;     // 5 cent: sarı 11'e kadar
    if (_tolerance <= 6) return 12.0;     // 6 cent: sarı 12'ye kadar
    if (_tolerance <= 7) return 13.0;     // 7 cent: sarı 13'e kadar
    if (_tolerance <= 8) return 14.0;     // 8 cent: sarı 14'e kadar
    if (_tolerance <= 9) return 15.0;     // 9 cent: sarı 15'e kadar
    return 16.0;                          // 10 cent: sarı 16'ya kadar
  }

  TuningStatus _getTuningStatusFromCents(double cents) {
    final absCents = cents.abs();
    if (absCents <= _tolerance) return TuningStatus.perfect;
    if (absCents <= _getYellowRange()) return TuningStatus.close;
    return TuningStatus.far;
  }

  String _getStatusTextFromCents(double cents) {
    final status = _getTuningStatusFromCents(cents);
    switch (status) {
      case TuningStatus.perfect:
        return 'Mükemmel';
      case TuningStatus.close:
      case TuningStatus.far:
        return cents > 0 ? 'Teli Gevşet' : 'Teli Sık';
      default:
        return '';
    }
  }

  void _resetTuningState() {
    _currentFrequency = 0.0;
    _currentNote = '';
    _centDifference = 0.0;
    _tuningStatus = TuningStatus.unknown;
    _statusColor = Colors.grey.shade800;
    _isStringTuned = false;
  }

  // Ayarları kaydet
  Future<void> _saveSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Temel ayarlar
      await prefs.setDouble('centSensitivity', _centSensitivity);
      await prefs.setDouble('tolerance', _tolerance);
      await prefs.setInt('noteDisplayMode', _noteDisplayMode.index);
      
      // Enstrüman ve akort ayarları
      await prefs.setString('currentInstrumentName', _currentInstrument.name);
      await prefs.setString('currentTuningName', _currentTuning.name);
      
    } catch (e) {
      print('Ayarlar kaydedilirken hata: $e');
    }
  }

  // Ayarları yükle
  Future<void> _loadSettings() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      
      // Cent hassasiyeti
      final savedCentSensitivity = prefs.getDouble('centSensitivity');
      if (savedCentSensitivity != null) {
        _centSensitivity = savedCentSensitivity;
      }
      
      // Tolerans
      final savedTolerance = prefs.getDouble('tolerance');
      if (savedTolerance != null) {
        _tolerance = savedTolerance;
      }
      
      // Nota gösterim modu
      final savedNoteDisplayMode = prefs.getInt('noteDisplayMode');
      if (savedNoteDisplayMode != null && savedNoteDisplayMode < NoteDisplayMode.values.length) {
        _noteDisplayMode = NoteDisplayMode.values[savedNoteDisplayMode];
      }
      
      // Enstrüman ve akort ayarları
      final savedInstrumentName = prefs.getString('currentInstrumentName');
      if (savedInstrumentName != null) {
        final savedInstrument = Instrument.all.firstWhere(
          (instrument) => instrument.name == savedInstrumentName,
          orElse: () => Instrument.all.first,
        );
        _currentInstrument = savedInstrument;
        
        // Akort ayarını da yükle
        final savedTuningName = prefs.getString('currentTuningName');
        if (savedTuningName != null) {
          final savedTuning = savedInstrument.tunings.firstWhere(
            (tuning) => tuning.name == savedTuningName,
            orElse: () => savedInstrument.tunings.first,
          );
          _currentTuning = savedTuning;
        } else {
          _currentTuning = savedInstrument.tunings.first;
        }
        
        // Akort kilitleme listesini güncelle
        _tunedStrings = List.filled(_currentTuning.notes.length, false);
      }
      
      notifyListeners();
    } catch (e) {
      print('Ayarlar yüklenirken hata: $e');
    }
  }

  @override
  void dispose() {
    stopListening();
    _errorSubscription?.cancel();
    _tunerService.dispose();
    super.dispose();
  }
} 