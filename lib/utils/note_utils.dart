import 'dart:math';

class NoteUtils {
  // İngilizce notaları Türkçe karşılıkları - bemol/diyez güncellemesi
  static const Map<String, String> _englishToTurkish = {
    'C': 'Do',
    'C#': 'Do#',
    'Db': 'Reb', // Re bemol
    'D': 'Re',
    'D#': 'Re#', // Eski versiyon uyumluluğu için
    'Eb': 'Mib', // Mi bemol
    'E': 'Mi',
    'F': 'Fa',
    'F#': 'Fa#',
    'Gb': 'Solb', // Sol bemol
    'G': 'Sol',
    'G#': 'Sol#',
    'Ab': 'Lab', // La bemol
    'A': 'La',
    'A#': 'La#', // Eski versiyon uyumluluğu için
    'Bb': 'Sib', // Si bemol
    'B': 'Si',
  };

  // Türkçe notaları İngilizce karşılıkları - bemol/diyez güncellemesi
  static const Map<String, String> _turkishToEnglish = {
    'Do': 'C',
    'Do#': 'C#',
    'Reb': 'Db',
    'Re': 'D',
    'Re#': 'D#',
    'Mib': 'Eb', // Mi bemol
    'Mi': 'E',
    'Fa': 'F',
    'Fa#': 'F#',
    'Solb': 'Gb',
    'Sol': 'G',
    'Sol#': 'G#',
    'Lab': 'Ab',
    'La': 'A',
    'La#': 'A#',
    'Sib': 'Bb', // Si bemol
    'Si': 'B',
  };

  /// İngilizce notayı Türkçe'ye çevirir (örn: "Db4" -> "Reb4")
  static String toTurkish(String englishNote) {
    if (englishNote.isEmpty) return '';

    // DÜZELTİLDİ: Regex'e 'b' (bemol) karakteri eklendi.
    final match = RegExp(r'([A-G][#b]?)(\d*)').firstMatch(englishNote);
    if (match == null) return englishNote;

    final noteName = match.group(1)!;
    final octave = match.group(2) ?? '';

    final turkishNote = _englishToTurkish[noteName] ?? noteName;
    return turkishNote + octave;
  }

  /// Türkçe notayı İngilizce'ye çevirir (örn: "Reb4" -> "Db4")
  static String toEnglish(String turkishNote) {
    if (turkishNote.isEmpty) return '';

    // DÜZELTİLDİ: Regex'e 'b' (bemol) karakteri eklendi.
    final match = RegExp(r'([A-ZÇĞİÖŞÜçğıöşü]+[#b]?)(\d*)').firstMatch(turkishNote);
    if (match == null) return turkishNote;

    final noteName = match.group(1)!;
    final octave = match.group(2) ?? '';

    final englishNote = _turkishToEnglish[noteName] ?? noteName;
    return englishNote + octave;
  }

  /// Nota gösterimi türüne göre formatla
  static String formatNote(String note, {bool useTurkish = false}) {
    if (useTurkish) {
      return toTurkish(note);
    } else {
      return note;
    }
  }

  /// Her iki gösterimi de birlikte göster (kısa format)
  static String formatNoteBoth(String note) {
    final english = note;
    final turkish = toTurkish(note);

    if (english == turkish) {
      return english;
    }

    // Oktav numarasını kaldır (tel seçiminde gereksiz)
    final englishNote = english.replaceAll(RegExp(r'\d+'), '');
    final turkishNote = turkish.replaceAll(RegExp(r'\d+'), '');

    // Daha kısa format: "C#/Do#"
    return '$englishNote/$turkishNote';
  }

  /// Sadece nota ismini döndür (oktav olmadan)
  static String getNoteNameOnly(String note, {bool useTurkish = false}) {
    if (note.isEmpty) return '';

    final cleanNote = note.replaceAll(RegExp(r'\d+'), '');
    return useTurkish ? toTurkish(cleanNote) : cleanNote;
  }

  /// Frekansı en yakın nota ve oktavına çevirir (örn: 440.0 -> "A4")
  static String frequencyToNote(double frequency) {
    if (frequency <= 0) return '';
    
    const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    
    // MIDI nota formülü - A4 = 440Hz = MIDI Note 69
    double midiNote = 69 + 12 * (log(frequency / 440.0) / log(2));
    int roundedMidi = midiNote.round();
    
    // Güvenli aralık kontrolü (C0-B8 arası)
    roundedMidi = roundedMidi.clamp(12, 119); // C1-B8 arası
    
    int noteIndex = roundedMidi % 12;
    int octave = (roundedMidi ~/ 12) - 1;
    
    // Debug çıktısı - Sadece gerektiğinde
    // final detectedNote = '${notes[noteIndex]}$octave';
    // print("FREQ->NOTE DEBUG: ${frequency.toStringAsFixed(2)}Hz -> MIDI:$roundedMidi -> $detectedNote");
    
    return '${notes[noteIndex]}$octave';
  }
} 