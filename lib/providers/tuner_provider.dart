import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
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
  List<Instrument> get instruments => Instrument.all;
  
  // --- Akort Kilitleme Getter'ları ---
  bool get isStringTuned => _isStringTuned;
  List<bool> get tunedStrings => _tunedStrings;
  
  void startTuning() => startListening();
  void setCentSensitivity(double sensitivity) {
    _centSensitivity = sensitivity;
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
  }

  // --- KONTROL METOTLARI ---

  void setInstrument(Instrument instrument) {
    _currentInstrument = instrument;
    setTuning(instrument.tunings.first);
  }

  void setTuning(Tuning tuning) {
    _currentTuning = tuning;
    _currentStringIndex = 0;
    _tunedStrings = List.filled(tuning.notes.length, false);
    _resetTuningState();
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
    if (absCents <= 2.0) return const Color(0xFF4CAF50); // Yeşil
    if (absCents <= 10.0) return const Color(0xFFFFC107); // Sarı
    return const Color(0xFFF44336); // Kırmızı
  }

  TuningStatus _getTuningStatusFromCents(double cents) {
    final absCents = cents.abs();
    if (absCents <= 2.0) return TuningStatus.perfect;
    if (absCents <= _centSensitivity) return TuningStatus.close;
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

  @override
  void dispose() {
    stopListening();
    _errorSubscription?.cancel();
    _tunerService.dispose();
    super.dispose();
  }
} 