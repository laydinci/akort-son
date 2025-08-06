import 'dart:async';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:wakelock_plus/wakelock_plus.dart';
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
  double _tolerance = 8.0; // Yeni: Yeşil tolerans ayarı (0-10 cent) - Si notası için artırıldı
  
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
  
  String get formattedTargetNote {
    if (_isChromaticMode || _currentStringIndex >= _currentTuning.notes.length) {
      return formattedCurrentNote; // Kromatik modda mevcut nota hedef olur
    }
    
    final targetNote = _currentTuning.notes[_currentStringIndex];
    if (targetNote.isEmpty) return '';
    
    // NoteDisplayMode'a göre formatlama yapalım
    switch (_noteDisplayMode) {
      case NoteDisplayMode.english:
        return targetNote;
      case NoteDisplayMode.turkish:
        return NoteUtils.toTurkish(targetNote);
      case NoteDisplayMode.both:
        final turkishNote = NoteUtils.toTurkish(targetNote);
        return '$targetNote / $turkishNote';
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
      // Ekranı açık tut
      await WakelockPlus.enable();
      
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
    _isListening = false;
    
    // Cancel subscription first to prevent memory leaks
    await _pitchSubscription?.cancel();
    _pitchSubscription = null;
    
    // Then stop the service
    await _tunerService.stop();
    
    // Ekran kilidini kaldır
    await WakelockPlus.disable();
    
    _resetTuningState();
    _statusText = 'Durduruldu';
    notifyListeners();
  }

  // --- ANA AKORT MANTIĞI (LOGLAMALI VERSİYON) ---

  void _processPitchAnalysis(PitchAnalysisResult result) {
    if (result.confidence < 0.75) return;

    double frequency = result.pitch;

    // Bas gitar için özel frekans kontrolü
    if (_currentInstrument.type == InstrumentType.bass && !_isChromaticMode) {
      final targetFreq = _currentTuning.frequencies[_currentStringIndex];
      
      // Bas gitar için çok daha esnek frekans kontrolü
      // Hedef frekansın 0.1 katı ile 6 katı arasında olmalı
      final minFreq = targetFreq * 0.1;
      final maxFreq = targetFreq * 6.0;
      
      if (frequency < minFreq || frequency > maxFreq) {
        return; // Bu frekans aralığında değilse işleme
      }
      
      // Bas gitar için frekansı hedef frekansa yakın bir değere ayarla
      // Bu, oktav farkını düzeltir
      if (frequency > targetFreq * 1.5) {
        // Eğer frekans hedef frekansın 1.5 katından büyükse, oktav düşür
        frequency = frequency / 2.0;
      } else if (frequency < targetFreq * 0.7) {
        // Eğer frekans hedef frekansın 0.7 katından küçükse, oktav yükselt
        frequency = frequency * 2.0;
      }
    } else if (!_isChromaticMode && !_currentInstrument.isFrequencyPlayable(frequency, marginPercent: 100.0)) {
      // KISA SAP BAGLAMA için özel debug
      if (_currentInstrument.type == InstrumentType.shortNeckBaglama && frequency >= 430 && frequency <= 450) {
        print("🚨 KISA SAP A4 SORUNU: ${frequency.toStringAsFixed(2)}Hz reddedildi!");
        print("   Enstrüman range: ${_currentInstrument.lowestFrequency.toStringAsFixed(2)}-${_currentInstrument.highestFrequency.toStringAsFixed(2)}Hz");
        print("   A4 test edildi ama reddedildi!");
      }
      return;
    }

    _currentFrequency = frequency;
    
    // Bas gitar için özel nota algılama
    if (_currentInstrument.type == InstrumentType.bass && !_isChromaticMode) {
      // Bas gitar için hedef nota tabanını doğrudan kullan
      final targetNoteName = _currentTuning.notes[_currentStringIndex];
      _currentNote = targetNoteName; // Hedef notayı doğrudan kullan
    } else {
      _currentNote = NoteUtils.frequencyToNote(frequency);
    }

    // Manuel modda işlemleri gerçekleştir
    
    // Debug bilgileri: Gerektiğinde açılabilir
    // print("--- CENT HESAPLAMA DETAYLARI (ÖNCE) ---");
    // print("MOD: ${_isChromaticMode ? 'Kromatik' : 'Manuel'}");
    // print("GELEN SES: ${_currentFrequency.toStringAsFixed(2)} Hz (Nota: $_currentNote)");
    // print("İLK HEDEF: ${targetFreq.toStringAsFixed(2)} Hz (Nota: $targetNoteName)");
    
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
    
    // ÖZEL: Si notası için enharmonic kontrolü (Si = B, Sib = Bb)
    final normalizedTarget = _normalizeNoteName(targetNoteBase);
    final normalizedDetected = _normalizeNoteName(detectedNoteBase);

    // Debug bilgileri: Sadece gerektiğinde
    // print("===== MANUEL MOD DEBUG (${targetNoteBase}) =====");
    // print("Karşılaştırma: $normalizedDetected == $normalizedTarget ? ${normalizedDetected == normalizedTarget}");

    // Eğer algılanan nota, hedeflenen notayla (oktavsız) aynıysa...
    if (normalizedDetected == normalizedTarget) {
      // print(">>> DOĞRU TEL - Yeşil olmalı");
      
      // --- BAS GİTAR İÇİN ÖZEL OKTAV MANTIĞI ---
      double smartTargetFreq = 0.0;
      
      // Bas gitar için hedef frekansı doğrudan kullan
      if (_currentInstrument.type == InstrumentType.bass) {
        smartTargetFreq = _currentTuning.frequencies[_currentStringIndex]; // Hedef frekansı doğrudan kullan
      } 
      // KISA SAP BAGLAMA ve diğer enstrümanlar için iyileştirilmiş oktav mantığı
      else {
        // Önce tanımlı tuning frekansını kontrol et
        final definedTargetFreq = _currentTuning.frequencies[_currentStringIndex];
        final centDiffToDefined = Instrument.calculateCents(_currentFrequency, definedTargetFreq).abs();
        
        // Debug: Sadece sorunlu durumlar için
        // print("🎯 DEBUG: ${_currentInstrument.name} - Tel ${_currentStringIndex + 1}: ${definedTargetFreq.toStringAsFixed(2)}Hz");
        
        // Eğer tanımlı frekansa 60 cent'ten yakınsa, doğrudan kullan
        // ÖZEL: A4 için 80 cent toleransı (kısa sap bağlama son tel için)
        final toleranceForNote = (targetNoteBase == 'A' && definedTargetFreq == 440.0) ? 80.0 : 60.0;
        
        if (centDiffToDefined <= toleranceForNote) {
          smartTargetFreq = definedTargetFreq;
          if (targetNoteBase == 'A' || targetNoteBase == 'B') {
            print("Tanımlı frekansta kalıyor: ${smartTargetFreq.toStringAsFixed(2)}Hz (tolerans: $toleranceForNote)");
          }
        } else {
          // Aksi takdirde oktav mantığı uygula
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
          if (targetNoteBase == 'A' || targetNoteBase == 'B') {
            print("Oktav mantığı uygulandı: ${smartTargetFreq.toStringAsFixed(2)}Hz (hedef: $targetNoteBase)");
          }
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
      
      // TÜM NOTALAR için renk debug
      double effectiveTolerance = _tolerance;
      if (_currentInstrument.type == InstrumentType.shortNeckBaglama) {
        if (_currentNote.startsWith('A') || _currentNote.startsWith('B')) {
          effectiveTolerance = _tolerance * 2.0;
        } else {
          effectiveTolerance = _tolerance * 1.5;
        }
      } else if (_currentInstrument.type == InstrumentType.longNeckBaglama) {
        effectiveTolerance = _tolerance * 1.8;
      } else if (_currentNote.startsWith('B')) {
        effectiveTolerance = _tolerance * 1.5;
      }
      // print("RENK DEBUG (${targetNoteBase}): Cent farkı: ${_centDifference.toStringAsFixed(1)}, Tolerans: ${effectiveTolerance.toStringAsFixed(1)}, Renk: ${_statusColor.value.toRadixString(16)}");

    } else {
      // print(">>> YANLIŞ TEL - Kırmızı olmalı");
      
      // --- "YANLIŞ TEL" DURUMU BURADA ELE ALINIR ---
      _tuningStatus = TuningStatus.wrong;
      _statusText = 'Yanlış Tel ($detectedNoteBase)';
      
      // Göstergeyi ortada sabitle
      _centDifference = 0.0; 
      
      // Rengi KIRMIZI yap
      _statusColor = const Color(0xFFF44336); // Kırmızı
    }
  }
  
  // Nota isimlerini normalleştir (enharmonic eşdeğerleri)
  String _normalizeNoteName(String noteName) {
    switch (noteName.toUpperCase()) {
      case 'A#': return 'Bb';
      case 'C#': return 'Db'; 
      case 'D#': return 'Eb';
      case 'F#': return 'Gb';
      case 'G#': return 'Ab';
      // Ters yönde de kontrol et (Si notası için kritik)
      case 'BB': return 'Bb';  // Si bemol
      case 'DB': return 'Db';  // Re bemol  
      case 'EB': return 'Eb';  // Mi bemol
      case 'GB': return 'Gb';  // Sol bemol
      case 'AB': return 'Ab';  // La bemol
      default: return noteName.toUpperCase();
    }
  }

  // --- YARDIMCI METOTLAR ---

  Color _getTuningColor(double cents) {
    final absCents = cents.abs();
    
    // Bas gitar için daha esnek tolerans
    double effectiveTolerance = _tolerance;
    if (_currentInstrument.type == InstrumentType.bass && !_isChromaticMode) {
      effectiveTolerance = _tolerance * 2.0; // Bas gitar için 2 kat tolerans
    }
    
    // KISA SAP BAGLAMA için özel tolerans (A4 son tel sorunu için)
    if (_currentInstrument.type == InstrumentType.shortNeckBaglama) {
      // Kısa sap bağlamada son tel (A4) ve Si notası için uzun sap gibi esnek tolerans
      if (_currentNote.startsWith('A') || _currentNote.startsWith('B')) {
        effectiveTolerance = _tolerance * 2.0; // Uzun sap bağlama ile aynı tolerans
      } else {
        effectiveTolerance = _tolerance * 1.5; // Diğer notalar için de biraz esnek
      }
    }
    // Uzun sap bağlama için genel esnek tolerans (zaten çalışıyor)
    else if (_currentInstrument.type == InstrumentType.longNeckBaglama) {
      effectiveTolerance = _tolerance * 1.8; // Uzun sap genel toleransı
    }
    // Si notası için özel tolerans (tüm enstrümanlarda)
    else if (_currentNote.startsWith('B')) {
      effectiveTolerance = _tolerance * 1.5; // Si notası için 1.5 kat tolerans
    }
    
    if (absCents <= effectiveTolerance) return const Color(0xFF4CAF50); // Yeşil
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
    
    // Bas gitar için daha esnek tolerans
    double effectiveTolerance = _tolerance;
    if (_currentInstrument.type == InstrumentType.bass && !_isChromaticMode) {
      effectiveTolerance = _tolerance * 2.0; // Bas gitar için 2 kat tolerans
    }
    
    if (absCents <= effectiveTolerance) return TuningStatus.perfect;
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
      // print('Ayarlar kaydedilirken hata: $e'); // Debug için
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
      // print('Ayarlar yüklenirken hata: $e'); // Debug için
    }
  }

  @override
  void dispose() {
    // Stop listening and clean up subscriptions
    if (_isListening) {
      _isListening = false;
      _pitchSubscription?.cancel();
      _pitchSubscription = null;
      
      // Ekran kilidini kaldır
      WakelockPlus.disable();
    }
    
    _errorSubscription?.cancel();
    _errorSubscription = null;
    
    // Dispose the service last
    _tunerService.dispose();
    
    super.dispose();
  }
} 