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
  double get lowestFrequency => frequencies.reduce(min);
  double get highestFrequency => frequencies.reduce(max);

  // Check if a frequency is within the tunable range (with some margin)
  bool isFrequencyInRange(double frequency, {double marginPercent = 20.0}) {
    final lowest = lowestFrequency * (1 - marginPercent / 100);
    final highest = highestFrequency * (1 + marginPercent / 100);
    return frequency >= lowest && frequency <= highest;
  }

  // Find the closest string for a given frequency
  int findClosestString(double frequency) {
    if (!isFrequencyInRange(frequency)) return -1;
    
    var minDiff = double.infinity;
    var closestIndex = -1;
    
    for (var i = 0; i < frequencies.length; i++) {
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
    
    return {
      'note': notes[index],
      'frequency': frequencies[index],
      'octave': int.parse(notes[index].substring(notes[index].length - 1)),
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
    const noteValues = {
      'C': 0, 'C#': 1, 'D': 2, 'D#': 3, 'E': 4, 'F': 5,
      'F#': 6, 'G': 7, 'G#': 8, 'A': 9, 'A#': 10, 'B': 11
    };

    final match = RegExp(r'([A-G]#?)(\d+)').firstMatch(note);
    if (match == null) throw Exception('Geçersiz nota formatı');

    final noteName = match.group(1)!;
    final octave = int.parse(match.group(2)!);
    final noteValue = noteValues[noteName]!;
    final semitones = noteValue + (octave + 1) * 12;
    return 440 * pow(2, (semitones - 69) / 12).toDouble();
  }

  static int intervalToSemitones(String interval) {
    const intervals = {
      'P1': 0, 'm2': 1, 'M2': 2, 'm3': 3, 'M3': 4, 'P4': 5,
      'TT': 6, 'P5': 7, 'm6': 8, 'M6': 9, 'm7': 10, 'M7': 11, 'P8': 12
    };
    return intervals[interval] ?? 0;
  }

  static String transposeNote(String rootNote, int semitones) {
    const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];
    final match = RegExp(r'([A-G]#?)(\d+)').firstMatch(rootNote);
    if (match == null) throw Exception('Geçersiz nota formatı');

    final noteName = match.group(1)!;
    final octave = int.parse(match.group(2)!);
    var noteIndex = notes.indexOf(noteName);
    var newOctave = octave;

    noteIndex += semitones;
    newOctave += noteIndex ~/ 12;
    noteIndex = noteIndex % 12;

    return '${notes[noteIndex]}$newOctave';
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
    if (current <= 0 || target <= 0) return double.infinity;
    return 1200 * (log(current / target) / log(2));
  }

  static const Map<String, double> noteFrequencies = {
    'C1': 32.70,
    'C#1': 34.65,
    'D1': 36.71,
    'D#1': 38.89,
    'E1': 41.20,
    'F1': 43.65,
    'F#1': 46.25,
    'G1': 49.00,
    'G#1': 51.91,
    'A1': 55.00,
    'A#1': 58.27,
    'B1': 61.74,
    'C2': 65.41,
    'C#2': 69.30,
    'D2': 73.42,
    'D#2': 77.78,
    'E2': 82.41,
    'F2': 87.31,
    'F#2': 92.50,
    'G2': 98.00,
    'G#2': 103.83,
    'A2': 110.00,
    'A#2': 116.54,
    'B2': 123.47,
    'C3': 130.81,
    'C#3': 138.59,
    'D3': 146.83,
    'D#3': 155.56,
    'E3': 164.81,
    'F3': 174.61,
    'F#3': 185.00,
    'G3': 196.00,
    'G#3': 207.65,
    'A3': 220.00,
    'A#3': 233.08,
    'B3': 246.94,
    'C4': 261.63,
    'C#4': 277.18,
    'D4': 293.66,
    'D#4': 311.13,
    'E4': 329.63,
    'F4': 349.23,
    'F#4': 369.99,
    'G4': 392.00,
    'G#4': 415.30,
    'A4': 440.00,
    'A#4': 466.16,
    'B4': 493.88,
    'C5': 523.25,
    'C#5': 554.37,
    'D5': 587.33,
    'D#5': 622.25,
    'E5': 659.25,
    'F5': 698.46,
    'F#5': 739.99,
    'G5': 783.99,
  };

  static List<Instrument> get all => [
    // Gitar - Standart tuning: E A D G B E (en kalın telden ince tele)
    Instrument(
      type: InstrumentType.guitar,
      name: 'Gitar',
      strings: ['E2', 'A2', 'D3', 'G3', 'B3', 'E4'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [82.41, 110.00, 146.83, 196.00, 246.94, 329.63],
          notes: ['E2', 'A2', 'D3', 'G3', 'B3', 'E4'],
        ),
        Tuning(
          id: 'drop_d',
          name: 'Drop D',
          frequencies: [73.42, 110.00, 146.83, 196.00, 246.94, 329.63],
          notes: ['D2', 'A2', 'D3', 'G3', 'B3', 'E4'],
        ),
        Tuning(
          id: 'drop_c',
          name: 'Drop C',
          frequencies: [65.41, 98.00, 130.81, 174.61, 220.00, 293.66],
          notes: ['C2', 'G2', 'C3', 'F3', 'A3', 'D4'],
        ),
        Tuning(
          id: 'open_g',
          name: 'Açık G',
          frequencies: [73.42, 98.00, 146.83, 196.00, 246.94, 293.66],
          notes: ['D2', 'G2', 'D3', 'G3', 'B3', 'D4'],
        ),
        Tuning(
          id: 'open_d',
          name: 'Açık D',
          frequencies: [73.42, 110.00, 146.83, 185.00, 220.00, 293.66],
          notes: ['D2', 'A2', 'D3', 'F#3', 'A3', 'D4'],
        ),
      ],
    ),
    
    // Elektro Gitar - Aynı tuning gitar ile
    Instrument(
      type: InstrumentType.electricGuitar,
      name: 'Elektro Gitar',
      strings: ['E2', 'A2', 'D3', 'G3', 'B3', 'E4'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [82.41, 110.00, 146.83, 196.00, 246.94, 329.63],
          notes: ['E2', 'A2', 'D3', 'G3', 'B3', 'E4'],
        ),
        Tuning(
          id: 'drop_d',
          name: 'Drop D',
          frequencies: [73.42, 110.00, 146.83, 196.00, 246.94, 329.63],
          notes: ['D2', 'A2', 'D3', 'G3', 'B3', 'E4'],
        ),
        Tuning(
          id: 'drop_c',
          name: 'Drop C',
          frequencies: [65.41, 98.00, 130.81, 174.61, 220.00, 293.66],
          notes: ['C2', 'G2', 'C3', 'F3', 'A3', 'D4'],
        ),
        Tuning(
          id: 'drop_b',
          name: 'Drop B',
          frequencies: [61.74, 92.50, 123.47, 164.81, 207.65, 277.18],
          notes: ['B1', 'F#2', 'B2', 'E3', 'G#3', 'C#4'],
        ),
      ],
    ),
    
    // Bas Gitar - Standart tuning: E A D G (en kalın telden ince tele)
    Instrument(
      type: InstrumentType.bass,
      name: 'Bas Gitar',
      strings: ['E1', 'A1', 'D2', 'G2'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [41.20, 55.00, 73.42, 98.00],
          notes: ['E1', 'A1', 'D2', 'G2'],
        ),
        Tuning(
          id: 'drop_d',
          name: 'Drop D',
          frequencies: [36.71, 55.00, 73.42, 98.00],
          notes: ['D1', 'A1', 'D2', 'G2'],
        ),
        Tuning(
          id: 'drop_c',
          name: 'Drop C',
          frequencies: [32.70, 49.00, 65.41, 87.31],
          notes: ['C1', 'G1', 'C2', 'F2'],
        ),
      ],
    ),
    
    // Keman - Standart tuning: G D A E (en kalın telden ince tele)
    Instrument(
      type: InstrumentType.violin,
      name: 'Keman',
      strings: ['G3', 'D4', 'A4', 'E5'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [196.00, 293.66, 440.00, 659.25],
          notes: ['G3', 'D4', 'A4', 'E5'],
        ),
      ],
    ),
    
    // Mandolin - Çift teller: G G D D A A E E
    Instrument(
      type: InstrumentType.mandolin,
      name: 'Mandolin',
      strings: ['G3', 'G3', 'D4', 'D4', 'A4', 'A4', 'E5', 'E5'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [196.00, 196.00, 293.66, 293.66, 440.00, 440.00, 659.25, 659.25],
          notes: ['G3', 'G3', 'D4', 'D4', 'A4', 'A4', 'E5', 'E5'],
        ),
      ],
    ),
    
    // Ukulele - Standart tuning: G C E A (reentrant tuning - yüksek G)
    Instrument(
      type: InstrumentType.ukulele,
      name: 'Ukulele',
      strings: ['G4', 'C4', 'E4', 'A4'],
      tunings: [
        Tuning(
          id: 'standard',
          name: 'Standart',
          frequencies: [392.00, 261.63, 329.63, 440.00],
          notes: ['G4', 'C4', 'E4', 'A4'],
        ),
        Tuning(
          id: 'low_g',
          name: 'Alçak G',
          frequencies: [196.00, 261.63, 329.63, 440.00],
          notes: ['G3', 'C4', 'E4', 'A4'],
        ),
        Tuning(
          id: 'baritone',
          name: 'Bariton',
          frequencies: [146.83, 196.00, 246.94, 329.63],
          notes: ['D3', 'G3', 'B3', 'E4'],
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
    
    // Uzun Sap Bağlama - Geleneksel tuning: G D A (çift teller)
    Instrument(
      type: InstrumentType.longNeckBaglama,
      name: 'Uzun Sap Bağlama',
      strings: ['G2', 'G2', 'D3', 'D3', 'A3', 'A3'],
      tunings: [
        Tuning(
          id: 'kara_duzen',
          name: 'Kara Düzen',
          frequencies: [98.00, 98.00, 146.83, 146.83, 220.00, 220.00],
          notes: ['G2', 'G2', 'D3', 'D3', 'A3', 'A3'],
        ),
        Tuning(
          id: 'bozuk_duzen',
          name: 'Bozuk Düzen',
          frequencies: [98.00, 98.00, 146.83, 146.83, 196.00, 196.00],
          notes: ['G2', 'G2', 'D3', 'D3', 'G3', 'G3'],
        ),
        Tuning(
          id: 'mustezat_duzen',
          name: 'Müstezat Düzeni',
          frequencies: [87.31, 87.31, 130.81, 130.81, 196.00, 196.00],
          notes: ['F2', 'F2', 'C3', 'C3', 'G3', 'G3'],
        ),
      ],
    ),
    
    // Cura - Küçük bağlama
    Instrument(
      type: InstrumentType.shortNeckBaglama,
      name: 'Cura',
      strings: ['D4', 'D4', 'G4', 'G4', 'C5', 'C5'],
      tunings: [
        Tuning(
          id: 'cura_standard',
          name: 'Standart',
          frequencies: [293.66, 293.66, 392.00, 392.00, 523.25, 523.25],
          notes: ['D4', 'D4', 'G4', 'G4', 'C5', 'C5'],
        ),
        Tuning(
          id: 'cura_high',
          name: 'Yüksek',
          frequencies: [329.63, 329.63, 440.00, 440.00, 587.33, 587.33],
          notes: ['E4', 'E4', 'A4', 'A4', 'D5', 'D5'],
        ),
      ],
    ),
    
    // Tambura - Orta boy bağlama
    Instrument(
      type: InstrumentType.longNeckBaglama,
      name: 'Tambura',
      strings: ['C3', 'C3', 'G3', 'G3', 'D4', 'D4'],
      tunings: [
        Tuning(
          id: 'tambura_standard',
          name: 'Standart',
          frequencies: [130.81, 130.81, 196.00, 196.00, 293.66, 293.66],
          notes: ['C3', 'C3', 'G3', 'G3', 'D4', 'D4'],
        ),
      ],
    ),
    
    // Divan Sazı - En büyük bağlama
    Instrument(
      type: InstrumentType.longNeckBaglama,
      name: 'Divan Sazı',
      strings: ['E2', 'E2', 'B2', 'B2', 'F#3', 'F#3'],
      tunings: [
        Tuning(
          id: 'divan_standard',
          name: 'Standart',
          frequencies: [82.41, 82.41, 123.47, 123.47, 185.00, 185.00],
          notes: ['E2', 'E2', 'B2', 'B2', 'F#3', 'F#3'],
        ),
      ],
    ),
  ];
} 