import 'dart:math';
import 'package:flutter/foundation.dart';

enum InstrumentType {
  guitar,
  baglama,
  ukulele,
  violin,
  bass,
  electricGuitar,
  mandolin,
  shortNeckBaglama,
  longNeckBaglama,
  oud,
  cumbus,
}

class Tuning {
  final String id;
  final String name;
  final List<double> frequencies;
  final List<String> notes;

  const Tuning({
    required this.id,
    required this.name,
    required this.frequencies,
    required this.notes,
  });

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is Tuning && other.id == id;
  }

  @override
  int get hashCode => id.hashCode;

  // Get the frequency range for this tuning
  double get lowestFrequency => frequencies.where((f) => f > 0).reduce(min);
  double get highestFrequency => frequencies.where((f) => f > 0).reduce(max);

  // Check if a frequency is within the tunable range (with some margin)
  bool isFrequencyInRange(double frequency, {double marginPercent = 20.0}) {
    final lowest = lowestFrequency * (1 - marginPercent / 100);
    final highest = highestFrequency * (1 + marginPercent / 100);
    return frequency >= lowest && frequency <= highest;
  }

  // Find the closest string for a given frequency
  int findClosestString(double frequency) {
    if (frequency <= 0) return -1;

    var minDiff = double.infinity;
    var closestIndex = -1;

    for (var i = 0; i < frequencies.length; i++) {
      if (frequencies[i] <= 0) continue; // Skip empty strings
      final diff = (Instrument.calculateCents(frequency, frequencies[i])).abs();
      if (diff < minDiff) {
        minDiff = diff;
        closestIndex = i;
      }
    }

    return closestIndex;
  }

  // Get tuning info for a specific string
  Map<String, dynamic> getStringInfo(int index) {
    if (index < 0 || index >= frequencies.length) {
      throw RangeError('Geçersiz tel indeksi');
    }
    
    final note = notes[index];
    if (note.isEmpty) return {'note': '', 'frequency': 0.0, 'octave': 0};

    // DÜZELTİLDİ: Oktavı substring yerine RegExp ile güvenli bir şekilde al.
    final match = RegExp(r'(\d+)$').firstMatch(note);
    final octave = match != null ? int.parse(match.group(1)!) : 0;
    
    return {
      'note': note,
      'frequency': frequencies[index],
      'octave': octave,
    };
  }

  factory Tuning.fromRootNote(String rootNote, List<String> intervals) {
    final rootFreq = noteToFrequency(rootNote);
    final frequencies = <double>[];
    final notes = <String>[];

    for (final interval in intervals) {
      final semitones = intervalToSemitones(interval);
      frequencies.add(rootFreq * pow(2, semitones / 12).toDouble());
      notes.add(transposeNote(rootNote, semitones));
    }

    return Tuning(
      id: '${rootNote}_tuning',
      name: '$rootNote Akort',
      frequencies: frequencies,
      notes: notes,
    );
  }

  // Create a custom tuning from a list of notes
  factory Tuning.custom(String name, List<String> notes) {
    final frequencies = notes.map((note) => noteToFrequency(note)).toList();
    return Tuning(
      id: name.toLowerCase().replaceAll(' ', '_'),
      name: name,
      frequencies: frequencies,
      notes: notes,
    );
  }

  // Transpose tuning to a different root note
  factory Tuning.transpose(Tuning baseTuning, String newRootNote) {
    // Calculate semitone difference
    final baseNote = baseTuning.notes.first;
    final baseFreq = noteToFrequency(baseNote);
    final newFreq = noteToFrequency(newRootNote);
    final semitones = (12 * log(newFreq / baseFreq) / log(2)).round();

    final newNotes = <String>[];
    final newFrequencies = <double>[];

    for (int i = 0; i < baseTuning.notes.length; i++) {
      final transposedNote = transposeNote(baseTuning.notes[i], semitones);
      newNotes.add(transposedNote);
      newFrequencies.add(noteToFrequency(transposedNote));
    }

    return Tuning(
      id: '${baseTuning.id}_$newRootNote',
      name: '${baseTuning.name} ($newRootNote)',
      frequencies: newFrequencies,
      notes: newNotes,
    );
  }

  static double noteToFrequency(String note) {
    if (note.isEmpty) return 0.0;
    const noteValues = {
      'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4, 'F': 5,
      'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11
    };

    final match = RegExp(r'([A-G][#b]?)(\d+)').firstMatch(note);
    if (match == null) throw Exception('Geçersiz nota formatı: $note');

    final noteName = match.group(1)!;
    final octave = int.parse(match.group(2)!);
    final noteValue = noteValues[noteName]!;
    
    // MIDI Note Number Calculation (A4 = 69)
    final midiNote = noteValue + (octave + 1) * 12;
    return 440 * pow(2, (midiNote - 69) / 12).toDouble();
  }

  static int intervalToSemitones(String interval) {
    const intervals = {
      'P1': 0, 'm2': 1, 'M2': 2, 'm3': 3, 'M3': 4, 'P4': 5,
      'TT': 6, 'P5': 7, 'm6': 8, 'M6': 9, 'm7': 10, 'M7': 11, 'P8': 12
    };
    return intervals[interval] ?? 0;
  }

  static String transposeNote(String rootNote, int semitones) {
    if (rootNote.isEmpty) return '';
    const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    final match = RegExp(r'([A-G][#b]?)(\d+)').firstMatch(rootNote);
    if (match == null) throw Exception('Geçersiz nota formatı: $rootNote');

    final noteName = match.group(1)!;
    final octave = int.parse(match.group(2)!);
    
    const noteValues = {
      'C': 0, 'C#': 1, 'Db': 1, 'D': 2, 'D#': 3, 'Eb': 3, 'E': 4, 'F': 5,
      'F#': 6, 'Gb': 6, 'G': 7, 'G#': 8, 'Ab': 8, 'A': 9, 'A#': 10, 'Bb': 10, 'B': 11
    };
    var noteIndex = noteValues[noteName]!;
    
    var totalSemitones = noteIndex + semitones;
    var newOctave = octave + (totalSemitones ~/ 12);
    var newNoteIndex = totalSemitones % 12;
    if (newNoteIndex < 0) newNoteIndex += 12;

    return '${notes[newNoteIndex]}$newOctave';
  }
}

class Instrument {
  final InstrumentType type;
  final String name;
  final List<String> strings;
  final List<Tuning> tunings;

  const Instrument({
    required this.type,
    required this.name,
    required this.strings,
    required this.tunings,
  });

  // Get the frequency range for this instrument
  double get lowestFrequency {
    return tunings.map((t) => t.lowestFrequency).reduce(min);
  }

  double get highestFrequency {
    return tunings.map((t) => t.highestFrequency).reduce(max);
  }

  // Find a tuning by name
  Tuning? findTuning(String name) {
    try {
      return tunings.firstWhere((t) => t.name.toLowerCase() == name.toLowerCase());
    } catch (_) {
      return null;
    }
  }

  // Check if a frequency is playable on this instrument
  bool isFrequencyPlayable(double frequency, {double marginPercent = 20.0}) {
    final lowest = lowestFrequency * (1 - marginPercent / 100);
    final highest = highestFrequency * (1 + marginPercent / 100);
    return frequency >= lowest && frequency <= highest;
  }

  // Get tunings for a specific root note
  List<Tuning> getTuningsForRootNote(String rootNote) {
    final transposedTunings = <Tuning>[];

    for (final tuning in tunings) {
      try {
        final transposed = Tuning.transpose(tuning, rootNote);
        // Check if the transposed tuning is playable on this instrument
        if (transposed.lowestFrequency >= 20.0 && transposed.highestFrequency <= 4000.0) {
          transposedTunings.add(transposed);
        }
      } catch (e) {
        // Skip tunings that can't be transposed
        continue;
      }
    }

    return transposedTunings;
  }

  // Get available root notes for this instrument
  List<String> get availableRootNotes {
    const allNotes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    final availableNotes = <String>[];

    for (final note in allNotes) {
      // Try to transpose the first tuning to this note
      try {
        final testTuning = Tuning.transpose(tunings.first, '${note}3');
        if (testTuning.lowestFrequency >= 20.0 && testTuning.highestFrequency <= 4000.0) {
          availableNotes.add(note);
        }
      } catch (e) {
        // Skip notes that can't be used
        continue;
      }
    }

    return availableNotes;
  }

  // Calculate cents difference between two frequencies
  static double calculateCents(double current, double target) {
    if (current <= 0 || target <= 0) return 0.0; // Return 0 instead of infinity for UI stability
    return 1200 * (log(current / target) / log(2));
  }

  // DÜZELTİLDİ: Gereksiz noteFrequencies map'i kaldırıldı.
  // Bu map yerine her zaman Tuning.noteToFrequency() kullanılmalıdır.

  // Instrument.all listesi buraya gelecek...
  // (Listenin içeriği çok uzun olduğu için buraya eklemedim,
  // projenizdeki mevcut listeyi koruyun)
  static List<Instrument> get all => [
    // Gitar - Standart tuning: E B G D A E (alt telelden üst tele)
    Instrument(
      type: InstrumentType.guitar,
      name: 'Gitar',
      strings: ['E4', 'B3', 'G3', 'D3', 'A2', 'E2'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [329.63, 246.94, 196.00, 146.83, 110.00, 82.41],
          notes: ['E4', 'B3', 'G3', 'D3', 'A2', 'E2'],
        ),
        Tuning(
          id: 'drop_d',
          name: 'Drop D',
          frequencies: [329.63, 246.94, 196.00, 146.83, 110.00, 73.42],
          notes: ['E4', 'B3', 'G3', 'D3', 'A2', 'D2'],
        ),
        Tuning(
          id: 'drop_c',
          name: 'Drop C',
          frequencies: [293.66, 220.00, 174.61, 130.81, 98.00, 65.41],
          notes: ['D4', 'A3', 'F3', 'C3', 'G2', 'C2'],
        ),
        Tuning(
          id: 'open_g',
          name: 'Açık G',
          frequencies: [293.66, 246.94, 196.00, 146.83, 98.00, 73.42],
          notes: ['D4', 'B3', 'G3', 'D3', 'G2', 'D2'],
        ),
        Tuning(
          id: 'open_d',
          name: 'Açık D',
          frequencies: [293.66, 220.00, 185.00, 146.83, 110.00, 73.42],
          notes: ['D4', 'A3', 'F#3', 'D3', 'A2', 'D2'],
        ),
      ],
    ),
    
    // Elektro Gitar - Alt telelden üst tele
    Instrument(
      type: InstrumentType.electricGuitar,
      name: 'Elektro Gitar',
      strings: ['E4', 'B3', 'G3', 'D3', 'A2', 'E2'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [329.63, 246.94, 196.00, 146.83, 110.00, 82.41],
          notes: ['E4', 'B3', 'G3', 'D3', 'A2', 'E2'],
        ),
        Tuning(
          id: 'drop_d',
          name: 'Drop D',
          frequencies: [329.63, 246.94, 196.00, 146.83, 110.00, 73.42],
          notes: ['E4', 'B3', 'G3', 'D3', 'A2', 'D2'],
        ),
        Tuning(
          id: 'drop_c',
          name: 'Drop C',
          frequencies: [293.66, 220.00, 174.61, 130.81, 98.00, 65.41],
          notes: ['D4', 'A3', 'F3', 'C3', 'G2', 'C2'],
        ),
        Tuning(
          id: 'drop_b',
          name: 'Drop B',
          frequencies: [277.18, 207.65, 164.81, 123.47, 92.50, 61.74],
          notes: ['C#4', 'G#3', 'E3', 'B2', 'F#2', 'B1'],
        ),
      ],
    ),
    
    // Bas Gitar - Standart tuning: G D A E (alt telelden üst tele)
    Instrument(
      type: InstrumentType.bass,
      name: 'Bas Gitar',
      strings: ['G2', 'D2', 'A1', 'E1'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [98.00, 73.42, 55.00, 41.20],
          notes: ['G2', 'D2', 'A1', 'E1'],
        ),
        Tuning(
          id: 'drop_d',
          name: 'Drop D',
          frequencies: [98.00, 73.42, 55.00, 36.71],
          notes: ['G2', 'D2', 'A1', 'D1'],
        ),
        Tuning(
          id: 'drop_c',
          name: 'Drop C',
          frequencies: [87.31, 65.41, 49.00, 32.70],
          notes: ['F2', 'C2', 'G1', 'C1'],
        ),
      ],
    ),
    
    // Keman - Standart tuning: E A D G (alt telelden üst tele)
    Instrument(
      type: InstrumentType.violin,
      name: 'Keman',
      strings: ['E5', 'A4', 'D4', 'G3'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [659.25, 440.00, 293.66, 196.00],
          notes: ['E5', 'A4', 'D4', 'G3'],
        ),
      ],
    ),
    
    // Mandolin - Çift teller: E E A A D D G G (alt telelden üst tele)
    Instrument(
      type: InstrumentType.mandolin,
      name: 'Mandolin',
      strings: ['E5', 'E5', 'A4', 'A4', 'D4', 'D4', 'G3', 'G3'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [659.25, 659.25, 440.00, 440.00, 293.66, 293.66, 196.00, 196.00],
          notes: ['E5', 'E5', 'A4', 'A4', 'D4', 'D4', 'G3', 'G3'],
        ),
      ],
    ),
    
    // Ukulele - Standart tuning: A E C G (alt telelden üst tele - reentrant tuning)
    Instrument(
      type: InstrumentType.ukulele,
      name: 'Ukulele',
      strings: ['A4', 'E4', 'C4', 'G4'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [440.00, 329.63, 261.63, 392.00],
          notes: ['A4', 'E4', 'C4', 'G4'],
        ),
        Tuning(
          id: 'low_g',
          name: 'Alçak G',
          frequencies: [440.00, 329.63, 261.63, 196.00],
          notes: ['A4', 'E4', 'C4', 'G3'],
        ),
        Tuning(
          id: 'baritone',
          name: 'Bariton',
          frequencies: [329.63, 246.94, 196.00, 146.83],
          notes: ['E4', 'B3', 'G3', 'D3'],
        ),
      ],
    ),
    
    // Kısa Sap Bağlama - Çeşitli karar sesleri (çift teller) - alttan üste
    Instrument(
      type: InstrumentType.shortNeckBaglama,
      name: 'Kısa Sap Bağlama',
      strings: ['D4', 'D4', 'G4', 'G4', 'A4', 'A4'], // Re-Sol-La sıralaması
      tunings: [
        // LA KARAR: RE - SOL - LA (D - G - A) - En yaygın olan
        Tuning(
          id: 'la_karar',
          name: 'La Karar (Re-Sol-La)',
          frequencies: [293.66, 293.66, 392.00, 392.00, 440.00, 440.00], // D4-G4-A4
          notes: ['D4', 'D4', 'G4', 'G4', 'A4', 'A4'],
        ),
        // SİB KARAR: Mİ - LA - Sİ (E - A - B)
        Tuning(
          id: 'si_karar',
          name: 'Si Karar (Mi-La-Si)',
          frequencies: [329.63, 329.63, 440.00, 440.00, 493.88, 493.88], // E4-A4-B4
          notes: ['E4', 'E4', 'A4', 'A4', 'B4', 'B4'],
        ),
        // DO KARAR: FA - Sİ bemol - DO (F - Bb - C)
        Tuning(
          id: 'do_karar',
          name: 'Do Karar (Fa-Sib-Do)',
          frequencies: [349.23, 349.23, 466.16, 466.16, 523.25, 523.25], // F4-Bb4-C5
          notes: ['F4', 'F4', 'A#4', 'A#4', 'C5', 'C5'],
        ),
        // DO# KARAR: FA# - Sİ - DO# (F# - B - C#)
        Tuning(
          id: 'dod_karar',
          name: 'Do# Karar (Fa#-Si-Do#)',
          frequencies: [369.99, 369.99, 493.88, 493.88, 554.37, 554.37], // F#4-B4-C#5
          notes: ['F#4', 'F#4', 'B4', 'B4', 'C#5', 'C#5'],
        ),
        // RE KARAR: SOL - DO - RE (G - C - D)
        Tuning(
          id: 're_karar',
          name: 'Re Karar (Sol-Do-Re)',
          frequencies: [392.00, 392.00, 523.25, 523.25, 587.33, 587.33], // G4-C5-D5
          notes: ['G4', 'G4', 'C5', 'C5', 'D5', 'D5'],
        ),
        // MİL KARAR: LA - RE - Mİ (A - D - E)
        Tuning(
          id: 'mi_karar',
          name: 'Mi Karar (La-Re-Mi)',
          frequencies: [440.00, 440.00, 587.33, 587.33, 659.25, 659.25], // A4-D5-E5
          notes: ['A4', 'A4', 'D5', 'D5', 'E5', 'E5'],
        ),
        // FA KARAR: LAb - MIb - FA (Ab - Eb - F)
        Tuning(
          id: 'fa_karar',
          name: 'Fa Karar (Lab-Mib-Fa)',
          frequencies: [415.30, 415.30, 622.25, 622.25, 698.46, 698.46], // Ab4-Eb5-F5
          notes: ['G#4', 'G#4', 'D#5', 'D#5', 'F5', 'F5'],
        ),
        // FA# KARAR: Sİ - Mİ - FA# (B - E - F#)
        Tuning(
          id: 'fad_karar',
          name: 'Fa# Karar (Si-Mi-Fa#)',
          frequencies: [493.88, 493.88, 659.25, 659.25, 739.99, 739.99], // B4-E5-F#5
          notes: ['B4', 'B4', 'E5', 'E5', 'F#5', 'F#5'],
        ),
        // SOL KARAR: DO - FA - SOL (C - F - G)
        Tuning(
          id: 'sol_karar',
          name: 'Sol Karar (Do-Fa-Sol)',
          frequencies: [523.25, 523.25, 698.46, 698.46, 783.99, 783.99], // C5-F5-G5
          notes: ['C5', 'C5', 'F5', 'F5', 'G5', 'G5'],
        ),
        // Aşık Düzeni - Geleneksel
        Tuning(
          id: 'asik_duzen',
          name: 'Aşık Düzeni',
          frequencies: [329.63, 329.63, 440.00, 440.00, 493.88, 493.88], // E4-A4-B4
          notes: ['E4', 'E4', 'A4', 'A4', 'B4', 'B4'],
        ),
        // Bağlama Düzeni - Geleneksel
        Tuning(
          id: 'baglama_duzen',
          name: 'Bağlama Düzeni',
          frequencies: [293.66, 293.66, 392.00, 392.00, 440.00, 440.00], // D4-G4-A4
          notes: ['D4', 'D4', 'G4', 'G4', 'A4', 'A4'],
        ),
      ],
    ),
    
    // Uzun Sap Bağlama - Çeşitli karar sesleri (çift teller) - alttan üste
    Instrument(
      type: InstrumentType.longNeckBaglama,
      name: 'Uzun Sap Bağlama',
      strings: ['G2', 'G2', 'D3', 'D3', 'A3', 'A3'],
      tunings: [
        // Kara Düzen (Sol-Re-La) - En yaygın olan
        Tuning(
          id: 'kara_duzen',
          name: 'Kara Düzen (Sol-Re-La)',
          frequencies: [98.00, 98.00, 146.83, 146.83, 220.00, 220.00],
          notes: ['G2', 'G2', 'D3', 'D3', 'A3', 'A3'],
        ),
        // Bozuk Düzen (Sol-Re-Sol)
        Tuning(
          id: 'bozuk_duzen',
          name: 'Bozuk Düzen (Sol-Re-Sol)',
          frequencies: [98.00, 98.00, 146.83, 146.83, 196.00, 196.00],
          notes: ['G2', 'G2', 'D3', 'D3', 'G3', 'G3'],
        ),
        // Müstezat Düzeni (Fa-Do-Sol)
        Tuning(
          id: 'mustezat_duzen',
          name: 'Müstezat Düzeni (Fa-Do-Sol)',
          frequencies: [87.31, 87.31, 130.81, 130.81, 196.00, 196.00],
          notes: ['F2', 'F2', 'C3', 'C3', 'G3', 'G3'],
        ),
        // LA KARAR düzenler - Kısa sapa uygun transpositions
        Tuning(
          id: 'la_karar_uzun',
          name: 'La Karar (Re-Sol-La)',
          frequencies: [73.42, 73.42, 98.00, 98.00, 146.83, 146.83], // D2-G2-D3
          notes: ['D2', 'D2', 'G2', 'G2', 'D3', 'D3'],
        ),
        // Sİ KARAR düzeni
        Tuning(
          id: 'si_karar_uzun',
          name: 'Si Karar (Mi-La-Si)',
          frequencies: [82.41, 82.41, 110.00, 110.00, 123.47, 123.47], // E2-A2-B2
          notes: ['E2', 'E2', 'A2', 'A2', 'B2', 'B2'],
        ),
        // DO KARAR düzeni
        Tuning(
          id: 'do_karar_uzun',
          name: 'Do Karar (Fa-Sib-Do)',
          frequencies: [87.31, 87.31, 116.54, 116.54, 130.81, 130.81], // F2-Bb2-C3
          notes: ['F2', 'F2', 'A#2', 'A#2', 'C3', 'C3'],
        ),
        // RE KARAR düzeni
        Tuning(
          id: 're_karar_uzun',
          name: 'Re Karar (Sol-Do-Re)',
          frequencies: [98.00, 98.00, 130.81, 130.81, 146.83, 146.83], // G2-C3-D3
          notes: ['G2', 'G2', 'C3', 'C3', 'D3', 'D3'],
        ),
        // Mİ KARAR düzeni
        Tuning(
          id: 'mi_karar_uzun',
          name: 'Mi Karar (La-Re-Mi)',
          frequencies: [110.00, 110.00, 146.83, 146.83, 164.81, 164.81], // A2-D3-E3
          notes: ['A2', 'A2', 'D3', 'D3', 'E3', 'E3'],
        ),
        // FA KARAR düzeni
        Tuning(
          id: 'fa_karar_uzun',
          name: 'Fa Karar (Lab-Mib-Fa)',
          frequencies: [103.83, 103.83, 155.56, 155.56, 174.61, 174.61], // Ab2-Eb3-F3
          notes: ['G#2', 'G#2', 'D#3', 'D#3', 'F3', 'F3'],
        ),
        // SOL KARAR düzeni
        Tuning(
          id: 'sol_karar_uzun',
          name: 'Sol Karar (Do-Fa-Sol)',
          frequencies: [130.81, 130.81, 174.61, 174.61, 196.00, 196.00], // C3-F3-G3
          notes: ['C3', 'C3', 'F3', 'F3', 'G3', 'G3'],
        ),
        // Geleneksel Düzenler
        Tuning(
          id: 'abdal_duzen',
          name: 'Abdal Düzeni',
          frequencies: [98.00, 98.00, 130.81, 130.81, 196.00, 196.00], // G2-C3-G3
          notes: ['G2', 'G2', 'C3', 'C3', 'G3', 'G3'],
        ),
        Tuning(
          id: 'misket_duzen',
          name: 'Misket Düzeni',
          frequencies: [98.00, 98.00, 138.59, 138.59, 207.65, 207.65], // G2-C#3-G#3
          notes: ['G2', 'G2', 'C#3', 'C#3', 'G#3', 'G#3'],
        ),
      ],
    ),
    
    // Cura - En küçük bağlama, çeşitli boyutlarda
    Instrument(
      type: InstrumentType.shortNeckBaglama,
      name: 'Cura',
      strings: ['D4', 'D4', 'G4', 'G4', 'C5', 'C5'],
      tunings: [
        // Standart Cura Düzenleri
        Tuning(
          id: 'cura_standard',
          name: 'Standart (Re-Sol-Do)',
          frequencies: [293.66, 293.66, 392.00, 392.00, 523.25, 523.25],
          notes: ['D4', 'D4', 'G4', 'G4', 'C5', 'C5'],
        ),
        Tuning(
          id: 'cura_high',
          name: 'Yüksek (Mi-La-Re)',
          frequencies: [329.63, 329.63, 440.00, 440.00, 587.33, 587.33],
          notes: ['E4', 'E4', 'A4', 'A4', 'D5', 'D5'],
        ),
        // Bağlama Curası
        Tuning(
          id: 'baglama_curasi',
          name: 'Bağlama Curası',
          frequencies: [329.63, 329.63, 440.00, 440.00, 523.25, 523.25],
          notes: ['E4', 'E4', 'A4', 'A4', 'C5', 'C5'],
        ),
        // Tambura Curası
        Tuning(
          id: 'tambura_curasi',
          name: 'Tambura Curası',
          frequencies: [293.66, 293.66, 392.00, 392.00, 440.00, 440.00],
          notes: ['D4', 'D4', 'G4', 'G4', 'A4', 'A4'],
        ),
        // Dede Sazı (Geleneksel)
        Tuning(
          id: 'dede_sazi',
          name: 'Dede Sazı',
          frequencies: [369.99, 369.99, 493.88, 493.88, 659.25, 659.25],
          notes: ['F#4', 'F#4', 'B4', 'B4', 'E5', 'E5'],
        ),
        // Parmak Cura (Teke bölgesi)
        Tuning(
          id: 'parmak_cura',
          name: 'Parmak Cura',
          frequencies: [392.00, 392.00, 523.25, 523.25, 698.46, 698.46],
          notes: ['G4', 'G4', 'C5', 'C5', 'F5', 'F5'],
        ),
        // Üç Telli Cura (3 string version)
        Tuning(
          id: 'uc_telli_cura',
          name: 'Üç Telli Cura',
          frequencies: [369.99, 493.88, 659.25, 659.25, 0, 0],
          notes: ['F#4', 'B4', 'E5', 'E5', '', ''],
        ),
        // Ege/Akdeniz Curası
        Tuning(
          id: 'ege_curasi',
          name: 'Ege/Akdeniz Curası',
          frequencies: [440.00, 440.00, 587.33, 587.33, 783.99, 783.99],
          notes: ['A4', 'A4', 'D5', 'D5', 'G5', 'G5'],
        ),
        // Karar Sesi Bazlı Düzenler
        Tuning(
          id: 'cura_la_karar',
          name: 'Cura La Karar',
          frequencies: [440.00, 440.00, 659.25, 659.25, 880.00, 880.00],
          notes: ['A4', 'A4', 'E5', 'E5', 'A5', 'A5'],
        ),
        Tuning(
          id: 'cura_sol_karar',
          name: 'Cura Sol Karar',
          frequencies: [392.00, 392.00, 587.33, 587.33, 783.99, 783.99],
          notes: ['G4', 'G4', 'D5', 'D5', 'G5', 'G5'],
        ),
      ],
    ),
    
    // Tambur - Orta boy bağlama (bağlama ile cura arası)
    Instrument(
      type: InstrumentType.longNeckBaglama,
      name: 'Tambur',
      strings: ['C3', 'C3', 'G3', 'G3', 'D4', 'D4'],
      tunings: [
        // Standart Tambur Düzenleri
        Tuning(
          id: 'tambur_standard',
          name: 'Standart (Do-Sol-Re)',
          frequencies: [130.81, 130.81, 196.00, 196.00, 293.66, 293.66],
          notes: ['C3', 'C3', 'G3', 'G3', 'D4', 'D4'],
        ),
        // Klasik Tambur Düzeni
        Tuning(
          id: 'tambur_klasik',
          name: 'Klasik Düzen',
          frequencies: [146.83, 146.83, 220.00, 220.00, 329.63, 329.63],
          notes: ['D3', 'D3', 'A3', 'A3', 'E4', 'E4'],
        ),
        // Yüksek Tambur
        Tuning(
          id: 'tambur_yuksek',
          name: 'Yüksek Tambur',
          frequencies: [164.81, 164.81, 246.94, 246.94, 369.99, 369.99],
          notes: ['E3', 'E3', 'B3', 'B3', 'F#4', 'F#4'],
        ),
        // Karar Sesi Düzenleri
        Tuning(
          id: 'tambur_la_karar',
          name: 'Tambur La Karar',
          frequencies: [146.83, 146.83, 220.00, 220.00, 329.63, 329.63],
          notes: ['D3', 'D3', 'A3', 'A3', 'E4', 'E4'],
        ),
        Tuning(
          id: 'tambur_sol_karar',
          name: 'Tambur Sol Karar',
          frequencies: [130.81, 130.81, 196.00, 196.00, 293.66, 293.66],
          notes: ['C3', 'C3', 'G3', 'G3', 'D4', 'D4'],
        ),
        Tuning(
          id: 'tambur_si_karar',
          name: 'Tambur Si Karar',
          frequencies: [164.81, 164.81, 246.94, 246.94, 369.99, 369.99],
          notes: ['E3', 'E3', 'B3', 'B3', 'F#4', 'F#4'],
        ),
        // Bölgesel Tambur Düzenleri
        Tuning(
          id: 'tambur_konya',
          name: 'Konya Tamburuу',
          frequencies: [123.47, 123.47, 185.00, 185.00, 277.18, 277.18],
          notes: ['B2', 'B2', 'F#3', 'F#3', 'C#4', 'C#4'],
        ),
        Tuning(
          id: 'tambur_erzurum',
          name: 'Erzurum Tamburu',
          frequencies: [138.59, 138.59, 207.65, 207.65, 311.13, 311.13],
          notes: ['C#3', 'C#3', 'G#3', 'G#3', 'D#4', 'D#4'],
        ),
        // Geleneksel Aşık Tamburu
        Tuning(
          id: 'asik_tamburu',
          name: 'Aşık Tamburu',
          frequencies: [146.83, 146.83, 220.00, 220.00, 293.66, 293.66],
          notes: ['D3', 'D3', 'A3', 'A3', 'D4', 'D4'],
        ),
      ],
    ),
    
    // Divan Sazı - En büyük bağlama (Meydan Sazı)
    Instrument(
      type: InstrumentType.longNeckBaglama,
      name: 'Divan Sazı',
      strings: ['E2', 'E2', 'B2', 'B2', 'F#3', 'F#3'],
      tunings: [
        // Standart Divan Düzenleri
        Tuning(
          id: 'divan_standard',
          name: 'Standart (Mi-Si-Fa#)',
          frequencies: [82.41, 82.41, 123.47, 123.47, 185.00, 185.00],
          notes: ['E2', 'E2', 'B2', 'B2', 'F#3', 'F#3'],
        ),
        // Karar Sesi Düzenleri
        Tuning(
          id: 'divan_la_karar',
          name: 'Divan La Karar (La-Mi-Si)',
          frequencies: [55.00, 55.00, 82.41, 82.41, 123.47, 123.47],
          notes: ['A1', 'A1', 'E2', 'E2', 'B2', 'B2'],
        ),
        Tuning(
          id: 'divan_si_karar',
          name: 'Divan Si Karar (Si-Fa#-Do#)',
          frequencies: [61.74, 61.74, 92.50, 92.50, 138.59, 138.59],
          notes: ['B1', 'B1', 'F#2', 'F#2', 'C#3', 'C#3'],
        ),
        Tuning(
          id: 'divan_do_karar',
          name: 'Divan Do Karar (Do-Sol-Re)',
          frequencies: [65.41, 65.41, 98.00, 98.00, 146.83, 146.83],
          notes: ['C2', 'C2', 'G2', 'G2', 'D3', 'D3'],
        ),
        Tuning(
          id: 'divan_re_karar',
          name: 'Divan Re Karar (Re-La-Mi)',
          frequencies: [73.42, 73.42, 110.00, 110.00, 164.81, 164.81],
          notes: ['D2', 'D2', 'A2', 'A2', 'E3', 'E3'],
        ),
        Tuning(
          id: 'divan_mi_karar',
          name: 'Divan Mi Karar (Mi-Si-Fa#)',
          frequencies: [82.41, 82.41, 123.47, 123.47, 185.00, 185.00],
          notes: ['E2', 'E2', 'B2', 'B2', 'F#3', 'F#3'],
        ),
        Tuning(
          id: 'divan_fa_karar',
          name: 'Divan Fa Karar (Fa-Do-Sol)',
          frequencies: [87.31, 87.31, 130.81, 130.81, 196.00, 196.00],
          notes: ['F2', 'F2', 'C3', 'C3', 'G3', 'G3'],
        ),
        Tuning(
          id: 'divan_sol_karar',
          name: 'Divan Sol Karar (Sol-Re-La)',
          frequencies: [98.00, 98.00, 146.83, 146.83, 220.00, 220.00],
          notes: ['G2', 'G2', 'D3', 'D3', 'A3', 'A3'],
        ),
        // Geleneksel Düzenler
        Tuning(
          id: 'meydan_sazi',
          name: 'Meydan Sazı Düzeni',
          frequencies: [73.42, 73.42, 110.00, 110.00, 164.81, 164.81],
          notes: ['D2', 'D2', 'A2', 'A2', 'E3', 'E3'],
        ),
        Tuning(
          id: 'divan_abdal',
          name: 'Divan Abdal Düzeni',
          frequencies: [69.30, 69.30, 103.83, 103.83, 155.56, 155.56],
          notes: ['C#2', 'C#2', 'G#2', 'G#2', 'D#3', 'D#3'],
        ),
        Tuning(
          id: 'divan_bozuk',
          name: 'Divan Bozuk Düzeni',
          frequencies: [77.78, 77.78, 116.54, 116.54, 174.61, 174.61],
          notes: ['D#2', 'D#2', 'A#2', 'A#2', 'F3', 'F3'],
        ),
        // Aşık Düzeni (En yaygın kullanılan)
        Tuning(
          id: 'divan_asik',
          name: 'Divan Aşık Düzeni',
          frequencies: [82.41, 82.41, 123.47, 123.47, 164.81, 164.81],
          notes: ['E2', 'E2', 'B2', 'B2', 'E3', 'E3'],
        ),
      ],
    ),
    
    // Ud - Kısa saplı lavta, Türk ve Arap versiyonları
    Instrument(
      type: InstrumentType.oud,
      name: 'Ud',
      strings: ['C3', 'F3', 'A3', 'D4', 'G4', 'C5'], // Türk ud akort düzeni (C F A D G C)
      tunings: [
        // Türk Ud Akort Düzenleri
        Tuning(
          id: 'turkish_standard',
          name: 'Türk Standart (Do-Fa-La-Re-Sol-Do)',
          frequencies: [130.81, 174.61, 220.00, 293.66, 392.00, 523.25],
          notes: ['C3', 'F3', 'A3', 'D4', 'G4', 'C5'],
        ),
        Tuning(
          id: 'turkish_bolahenk',
          name: 'Bolahenk Akort',
          frequencies: [146.83, 196.00, 246.94, 329.63, 440.00, 587.33],
          notes: ['D3', 'G3', 'B3', 'E4', 'A4', 'D5'],
        ),
        Tuning(
          id: 'turkish_suvek',
          name: 'Süvek Akort',
          frequencies: [123.47, 164.81, 207.65, 277.18, 369.99, 493.88],
          notes: ['B2', 'E3', 'G#3', 'C#4', 'F#4', 'B4'],
        ),
        // Arap Ud Akort Düzenleri (bir ton alçak)
        Tuning(
          id: 'arabic_standard',
          name: 'Arap Standart (Do-Fa-La-Re-Sol)',
          frequencies: [130.81, 174.61, 220.00, 293.66, 392.00, 0],
          notes: ['C3', 'F3', 'A3', 'D4', 'G4', ''],
        ),
        Tuning(
          id: 'arabic_rast',
          name: 'Arap Rast Makamı',
          frequencies: [123.47, 164.81, 220.00, 293.66, 392.00, 0],
          notes: ['B2', 'E3', 'A3', 'D4', 'G4', ''],
        ),
        Tuning(
          id: 'arabic_hijaz',
          name: 'Arap Hicaz Makamı',
          frequencies: [130.81, 174.61, 207.65, 293.66, 369.99, 0],
          notes: ['C3', 'F3', 'G#3', 'D4', 'F#4', ''],
        ),
        // İran (Barbat) Akort Düzenleri
        Tuning(
          id: 'barbat_standard',
          name: 'Barbat (İran Ud)',
          frequencies: [130.81, 174.61, 220.00, 293.66, 392.00, 0],
          notes: ['C3', 'F3', 'A3', 'D4', 'G4', ''],
        ),
        // Özel Akort Düzenleri
        Tuning(
          id: 'oud_maqam_segah',
          name: 'Segah Makamı',
          frequencies: [138.59, 174.61, 220.00, 293.66, 392.00, 0],
          notes: ['C#3', 'F3', 'A3', 'D4', 'G4', ''],
        ),
        Tuning(
          id: 'oud_maqam_bayati',
          name: 'Bayati Makamı',
          frequencies: [123.47, 174.61, 207.65, 293.66, 369.99, 0],
          notes: ['B2', 'F3', 'G#3', 'D4', 'F#4', ''],
        ),
      ],
    ),
    
    // Cümbüş - Modern Türk enstrümanı (1930 Zeynel Abidin)
    Instrument(
      type: InstrumentType.cumbus,
      name: 'Cümbüş',
      strings: ['C3', 'F3', 'A3', 'D4', 'G4', 'C5'], // Ud benzeri akort
      tunings: [
        // Standart Cümbüş Akort Düzenleri
        Tuning(
          id: 'cumbus_standard',
          name: 'Standart Cümbüş (Ud Benzeri)',
          frequencies: [130.81, 174.61, 220.00, 293.66, 392.00, 523.25],
          notes: ['C3', 'F3', 'A3', 'D4', 'G4', 'C5'],
        ),
        Tuning(
          id: 'cumbus_turkish',
          name: 'Türk Cümbüş Akort',
          frequencies: [146.83, 196.00, 246.94, 329.63, 440.00, 587.33],
          notes: ['D3', 'G3', 'B3', 'E4', 'A4', 'D5'],
        ),
        Tuning(
          id: 'cumbus_arabic',
          name: 'Arap Tarzı Cümbüş',
          frequencies: [123.47, 164.81, 220.00, 293.66, 392.00, 523.25],
          notes: ['B2', 'E3', 'A3', 'D4', 'G4', 'C5'],
        ),
        // Mandolin Cümbüş
        Tuning(
          id: 'mandolin_cumbus',
          name: 'Mandolin Cümbüş',
          frequencies: [196.00, 196.00, 293.66, 293.66, 440.00, 440.00],
          notes: ['G3', 'G3', 'D4', 'D4', 'A4', 'A4'],
        ),
        // Saz Cümbüş (Bağlama benzeri)
        Tuning(
          id: 'saz_cumbus',
          name: 'Saz Cümbüş',
          frequencies: [146.83, 146.83, 196.00, 196.00, 293.66, 293.66],
          notes: ['D3', 'D3', 'G3', 'G3', 'D4', 'D4'],
        ),
        // Cura Cümbüş
        Tuning(
          id: 'cura_cumbus',
          name: 'Cura Cümbüş',
          frequencies: [293.66, 293.66, 392.00, 392.00, 523.25, 523.25],
          notes: ['D4', 'D4', 'G4', 'G4', 'C5', 'C5'],
        ),
        // Gitar Cümbüş (6 tel)
        Tuning(
          id: 'guitar_cumbus',
          name: 'Gitar Cümbüş',
          frequencies: [329.63, 246.94, 196.00, 146.83, 110.00, 82.41],
          notes: ['E4', 'B3', 'G3', 'D3', 'A2', 'E2'],
        ),
        // Yayla Tambur Cümbüş (uzun sap)
        Tuning(
          id: 'yayli_tambur_cumbus',
          name: 'Yaylı Tambur Cümbüş',
          frequencies: [146.83, 146.83, 220.00, 220.00, 329.63, 329.63],
          notes: ['D3', 'D3', 'A3', 'A3', 'E4', 'E4'],
        ),
        // Ahşap Cümbüş (Ahenk benzeri)
        Tuning(
          id: 'ahenk_cumbus',
          name: 'Ahenk (Ahşap Cümbüş)',
          frequencies: [130.81, 174.61, 220.00, 293.66, 392.00, 523.25],
          notes: ['C3', 'F3', 'A3', 'D4', 'G4', 'C5'],
        ),
      ],
    ),
  ];
} 