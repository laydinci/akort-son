import 'dart:async';
import 'dart:math';
import 'package:flutter/foundation.dart';
import '../models/instrument.dart';
import '../services/tuner_service.dart';
import '../utils/note_utils.dart';
import 'package:flutter/material.dart';

enum TuningStatus {
  perfect,
  close,
  far,
  unknown,
  wrong,
}

enum NoteDisplayMode {
  english,     // C, D, E
  turkish,     // Do, Re, Mi
  both,        // C (Do), D (Re)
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
  String _rootNote = 'A';
  String _currentNote = '';
  double _centDifference = 0.0;
  Color _statusColor = Colors.white24;
  String _statusText = 'Ses Bekleniyor';
  double _centSensitivity = 10.0; // Kullanıcı ayarlanabilir hassasiyet
  NoteDisplayMode _noteDisplayMode = NoteDisplayMode.english; // Yeni: nota gösterim modu

  // Tüm olası kök notalar
  static const List<String> availableRootNotes = [
    'C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'
  ];

  // Tuning sensitivity constants
  static const double _inTuneCentsThreshold = 10.0;
  static const double _fineInTuneCentsThreshold = 5.0;
  static const double _farCentsThreshold = 40.0; // Kırmızı bölge eşiği
  static const double _closeCentsThreshold = 20.0; // Sarı bölge eşiği

  int _selectedStringIndex = 0;
  int get selectedStringIndex => _selectedStringIndex;
  double get centSensitivity => _centSensitivity;
  NoteDisplayMode get noteDisplayMode => _noteDisplayMode; // Yeni getter

  TunerProvider(this._tunerService) : 
    _currentInstrument = Instrument.all.first,
    _currentTuning = Instrument.all.first.tunings.first {
    _initialize();
    _setupErrorListener();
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

  Instrument get currentInstrument => _currentInstrument;
  Tuning get currentTuning => _currentTuning;
  int get currentStringIndex => _currentStringIndex;
  double get currentFrequency => _currentFrequency;
  double get targetFrequency => _currentTuning.frequencies[_currentStringIndex];
  bool get isListening => _isListening;
  TuningStatus get tuningStatus => _tuningStatus;
  String? get error => _error;
  bool get hasError => _error != null;
  String get rootNote => _rootNote;
  String get currentNote => _currentNote;
  double get centDifference => _centDifference;
  Color get statusColor => _statusColor;
  String get statusText => _statusText;

  // Calculate how far off the current frequency is from target
  double get tuningOffset {
    if (_currentFrequency <= 0) return 0;
    return Instrument.calculateCents(_currentFrequency, targetFrequency);
  }

  // Returns true if the current string is very precisely in tune
  bool get isPreciselyInTune => tuningOffset.abs() <= _fineInTuneCentsThreshold;

  // Nota gösterim modunu değiştir
  void setNoteDisplayMode(NoteDisplayMode mode) {
    _noteDisplayMode = mode;
    notifyListeners();
  }

  // Mevcut notayı seçili formatta göster
  String get formattedCurrentNote {
    switch (_noteDisplayMode) {
      case NoteDisplayMode.english:
        return _currentNote;
      case NoteDisplayMode.turkish:
        return NoteUtils.toTurkish(_currentNote);
      case NoteDisplayMode.both:
        return NoteUtils.formatNoteBoth(_currentNote);
    }
  }

  // Tel notalarını seçili formatta göster
  List<String> get formattedStringNotes {
    return _currentTuning.notes.map((note) {
      switch (_noteDisplayMode) {
        case NoteDisplayMode.english:
          return note;
        case NoteDisplayMode.turkish:
          return NoteUtils.toTurkish(note);
        case NoteDisplayMode.both:
          return NoteUtils.formatNoteBoth(note);
      }
    }).toList();
  }

  // Seçili telin notasını formatlı göster
  String get formattedTargetNote {
    final targetNote = _currentTuning.notes[_currentStringIndex];
    switch (_noteDisplayMode) {
      case NoteDisplayMode.english:
        return targetNote;
      case NoteDisplayMode.turkish:
        return NoteUtils.toTurkish(targetNote);
      case NoteDisplayMode.both:
        return NoteUtils.formatNoteBoth(targetNote);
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
    notifyListeners();
  }

  void setTuning(Tuning tuning) {
      _currentTuning = tuning;
    _currentStringIndex = 0;
    notifyListeners();
  }

  void setRootNote(String note) {
    _rootNote = note;
    // Eğer mevcut enstrüman için karar sesi değiştiriliyorsa, akorları güncelle
    _updateTuningsForRootNote();
    notifyListeners();
  }

  void setCentSensitivity(double sensitivity) {
    _centSensitivity = sensitivity;
    // Hassasiyet değiştiğinde renkleri güncelle
    if (_currentFrequency > 0) {
      _updateTuningStatus(_currentFrequency);
    }
      notifyListeners();
    }

  void _updateTuningsForRootNote() {
    // Seçili enstrüman için karar sesine göre akorları güncelle
    final transposedTunings = _currentInstrument.getTuningsForRootNote('${_rootNote}3');
    if (transposedTunings.isNotEmpty) {
      // İlk uygun akoru seç
      _currentTuning = transposedTunings.first;
      _currentStringIndex = 0;
    }
  }

  // Kullanıcı tanımlı hassasiyete göre renk hesaplama
  Color _getTuningColor(double centsDifference) {
    final absCents = centsDifference.abs();
    final sensitivity = _centSensitivity;
    
    if (absCents <= sensitivity * 0.5) {
      return Colors.green; // Mükemmel akort - yeşil
    } else if (absCents <= sensitivity) {
      return Colors.yellow; // Yakın - sarı
    } else if (absCents <= sensitivity * 2) {
      return Colors.orange; // Orta - turuncu
    } else {
      return Colors.red; // Uzak - kırmızı
    }
  }

  void _updateTuningStatus(double frequency) {
    if (frequency <= 0) {
      // Ses kesildiğinde son durumu koru
      return;
    }

    // Seçili tel için hedef frekansı al
    final targetFreq = _currentTuning.frequencies[_currentStringIndex];
    final targetNote = _currentTuning.notes[_currentStringIndex];
    
    // Mevcut frekansın notasını analiz et
    final analysis = _tunerService.analyzeFrequency(frequency);
    final currentNote = analysis['note'];
    
    // Oktav olmadan nota karşılaştırması
    final currentNoteWithoutOctave = currentNote.replaceAll(RegExp(r'\d+'), '');
    final targetNoteWithoutOctave = targetNote.replaceAll(RegExp(r'\d+'), '');
    
    // Nota doğruluğuna göre cent hesaplama
    double cents;
    if (currentNoteWithoutOctave == targetNoteWithoutOctave) {
      // Aynı nota ise, en yakın oktavdaki hedef frekansa göre cent hesapla
      final currentFreq = analysis['frequency'] as double;
      
      // En yakın oktavdaki hedef frekansı bul
      double adjustedTargetFreq = targetFreq;
      double ratio = currentFreq / targetFreq;
      
      if (ratio > 1.5) {
        // Çok yüksek, hedef frekansı bir oktav yukarı çıkar
        adjustedTargetFreq = targetFreq * 2;
      } else if (ratio < 0.75) {
        // Çok düşük, hedef frekansı bir oktav aşağı indir
        adjustedTargetFreq = targetFreq / 2;
      }
      
      cents = _tunerService.calculateCents(currentFreq, adjustedTargetFreq);
    } else {
      // Farklı nota ise, nota farkını göster
      final noteDistance = _calculateNoteDistance(currentNoteWithoutOctave, targetNoteWithoutOctave);
      cents = noteDistance * 100.0; // Her yarım ton 100 cent
      if (cents.abs() > 50) cents = cents.sign * 50; // Maksimum 50 cent göster
    }
    
    _centDifference = cents;
    _statusColor = _getTuningColor(cents);

    // Hassasiyete göre durum belirleme
    final sensitivity = _centSensitivity;
    if (currentNoteWithoutOctave != targetNoteWithoutOctave) {
      _tuningStatus = TuningStatus.wrong;
      _statusText = 'Yanlış Nota: $currentNoteWithoutOctave → $targetNoteWithoutOctave';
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

  // İki nota arasındaki yarım ton mesafesini hesapla
  int _calculateNoteDistance(String note1, String note2) {
    const noteValues = {
      'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5,
      'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11
    };
    
    final value1 = noteValues[note1] ?? 0;
    final value2 = noteValues[note2] ?? 0;
    
    int distance = value1 - value2;
    
    // En kısa mesafeyi bul (örneğin C'den B'ye 11 değil -1 olsun)
    if (distance > 6) distance -= 12;
    if (distance < -6) distance += 12;
    
    return distance;
  }

  void _processFrequency(double frequency) {
    if (frequency > 0) {
      _currentFrequency = frequency;
      
      // Yeni analiz fonksiyonunu kullan
      final analysis = _tunerService.analyzeFrequency(frequency);
      _currentNote = analysis['note'];
      
      // Seçili tel ile karşılaştır
      if (_currentStringIndex < _currentTuning.frequencies.length) {
        _updateTuningStatus(frequency);
      }
    }
    notifyListeners();
  }

  void setCurrentString(int index) {
    if (index >= 0 && index < _currentTuning.notes.length) {
      _currentStringIndex = index;
      notifyListeners();
    }
  }

  // Move to next string if current is in tune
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

        // Hata dinleyicisini ayarla
        _errorSubscription?.cancel();
        _errorSubscription = _tunerService.onError.listen((error) {
          _error = error;
          _statusText = 'Hata: $error';
          _statusColor = Colors.red;
          _isListening = false;
          notifyListeners();
        });

        // Pitch dinleyicisini ayarla
        _pitchSubscription?.cancel();
        _pitchSubscription = _tunerService.onPitch.listen(_processFrequency);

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
        notifyListeners();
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
    notifyListeners();
  }

  void _updateCurrentNote() {
    if (_currentFrequency > 0) {
      final noteMap = {
        'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5,
        'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11
      };

      final freq = _currentFrequency;
      final refFreq = 440.0; // A4
      final steps = (12 * log(freq / refFreq) / log(2)).round();
      final octave = ((steps + 57) / 12).floor(); // A4 is octave 4
      
      final noteIndex = (steps + 57) % 12;
      final note = noteMap.entries.firstWhere((e) => e.value == noteIndex).key;
      
      _currentNote = '$note$octave';
    } else {
      _currentNote = '';
    }
    notifyListeners();
  }

  @override
  void dispose() {
    stopListening();
    _pitchSubscription?.cancel();
    _errorSubscription?.cancel();
    _tunerService.dispose();
    super.dispose();
  }

  @override
  void onFrequencyChanged(double frequency) {
    _currentFrequency = frequency;
    _updateCurrentNote();
    _updateTuningStatus(frequency);
    notifyListeners();
  }

  // Getter'lar
  List<String> get availableNotes => availableRootNotes;
  List<Instrument> get instruments => Instrument.all;

  TuningStatus _getTuningStatus(double currentFrequency, double targetFrequency, String currentNote, String targetNote) {
    // Notaları oktav olmadan karşılaştır
    String currentNoteWithoutOctave = currentNote.replaceAll(RegExp(r'\d+'), '');
    String targetNoteWithoutOctave = targetNote.replaceAll(RegExp(r'\d+'), '');

    if (currentNoteWithoutOctave != targetNoteWithoutOctave) {
      return TuningStatus.wrong;
    }

    double difference = (currentFrequency - targetFrequency).abs();
    double percentage = difference / targetFrequency * 100;

    if (percentage <= 2.0) {
      return TuningStatus.perfect;
    } else if (percentage <= 5.0) {
      return TuningStatus.close;
    } else {
      return TuningStatus.far;
    }
  }

  void selectString(int index) {
    if (index >= 0 && index < currentInstrument.strings.length) {
      _selectedStringIndex = index;
      notifyListeners();
    }
  }

  void _handleTuningStatus(TuningStatus status) {
    _tuningStatus = status;
    switch (status) {
      case TuningStatus.perfect:
        _statusText = 'Mükemmel';
        _statusColor = Colors.green;
        break;
      case TuningStatus.close:
        _statusText = 'Yakın';
        _statusColor = Colors.yellow;
        break;
      case TuningStatus.far:
        _statusText = 'Uzak';
        _statusColor = Colors.red;
        break;
      case TuningStatus.wrong:
        _statusText = 'Yanlış Nota';
        _statusColor = Colors.red;
        break;
      case TuningStatus.unknown:
        _statusText = 'Ses Bekleniyor';
        _statusColor = Colors.white24;
        break;
    }
    notifyListeners();
  }

  void updateFrequency(double frequency) {
    _currentFrequency = frequency;
    _currentNote = _tunerService.getNote(frequency);
    _updateTuningStatus(frequency);
    notifyListeners();
  }

  double _calculateCentDifference(double frequency) {
    if (_currentNote.isEmpty) return 0.0;
    double targetFrequency = _getTargetFrequency(_currentNote);
    return 1200 * (log(frequency / targetFrequency) / log(2));
  }

  double _getTargetFrequency(String note) {
    // Temel notaların frekansları
    const Map<String, double> baseFrequencies = {
      'C': 261.63,
      'C#': 277.18,
      'D': 293.66,
      'D#': 311.13,
      'E': 329.63,
      'F': 349.23,
      'F#': 369.99,
      'G': 392.00,
      'G#': 415.30,
      'A': 440.00,
      'A#': 466.16,
      'B': 493.88,
    };
    
    return baseFrequencies[note.replaceAll(RegExp(r'\d+'), '')] ?? 440.0;
  }

  String _getNoteFromFrequency(double frequency) {
    if (frequency < 20) return '';
    
    const List<String> notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    double baseFreq = 440.0; // A4 referans frekansı
    int baseNote = 9; // A notasının dizindeki konumu
    
    double steps = 12 * log(frequency / baseFreq) / log(2);
    int noteIndex = (baseNote + steps.round()) % 12;
    if (noteIndex < 0) noteIndex += 12;
    
    return notes[noteIndex];
  }

  void setSelectedString(int index) {
    _selectedStringIndex = index;
    _currentStringIndex = index;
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
} 