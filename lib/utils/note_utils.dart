class NoteUtils {
  // İngilizce notaları Türkçe karşılıkları
  static const Map<String, String> _englishToTurkish = {
    'C': 'Do',
    'C#': 'Do#',
    'D': 'Re', 
    'D#': 'Re#',
    'E': 'Mi',
    'F': 'Fa',
    'F#': 'Fa#',
    'G': 'Sol',
    'G#': 'Sol#',
    'A': 'La',
    'A#': 'La#',
    'B': 'Si',
  };

  // Türkçe notaları İngilizce karşılıkları
  static const Map<String, String> _turkishToEnglish = {
    'Do': 'C',
    'Do#': 'C#',
    'Re': 'D',
    'Re#': 'D#', 
    'Mi': 'E',
    'Fa': 'F',
    'Fa#': 'F#',
    'Sol': 'G',
    'Sol#': 'G#',
    'La': 'A',
    'La#': 'A#',
    'Si': 'B',
  };

  /// İngilizce notayı Türkçe'ye çevirir (örn: "C4" -> "Do4")
  static String toTurkish(String englishNote) {
    if (englishNote.isEmpty) return '';
    
    final match = RegExp(r'([A-G]#?)(\d*)').firstMatch(englishNote);
    if (match == null) return englishNote;
    
    final noteName = match.group(1)!;
    final octave = match.group(2) ?? '';
    
    final turkishNote = _englishToTurkish[noteName] ?? noteName;
    return turkishNote + octave;
  }

  /// Türkçe notayı İngilizce'ye çevirir (örn: "Do4" -> "C4")
  static String toEnglish(String turkishNote) {
    if (turkishNote.isEmpty) return '';
    
    final match = RegExp(r'([A-ZÇĞıİÖŞÜçğıışü]+#?)(\d*)').firstMatch(turkishNote);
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
} 