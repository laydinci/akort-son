import 'dart:math';

enum InstrumentType {
  guitar,
  longNeckBaglama,
  shortNeckBaglama
}

class Instrument {
  final InstrumentType type;
  final String name;
  final List<String> strings;
  final Map<String, List<double>> tunings;

  const Instrument({
    required this.type,
    required this.name,
    required this.strings,
    required this.tunings,
  });

  static const Map<String, double> noteFrequencies = {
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
  };

  static const guitar = Instrument(
    type: InstrumentType.guitar,
    name: 'Gitar',
    strings: ['E2', 'A2', 'D3', 'G3', 'B3', 'E4'],
    tunings: {
      'Standard': [82.41, 110.00, 146.83, 196.00, 246.94, 329.63],
      'Drop D': [73.42, 110.00, 146.83, 196.00, 246.94, 329.63],
    },
  );

  static const longNeckBaglama = Instrument(
    type: InstrumentType.longNeckBaglama,
    name: 'Uzun Sap Bağlama',
    strings: ['G3', 'G3', 'D4'],
    tunings: {
      'La': [392.00, 392.00, 587.33],
      'Sol': [392.00, 392.00, 587.33],
      'Mi': [329.63, 329.63, 493.88],
      'Re': [293.66, 293.66, 440.00],
    },
  );

  static const shortNeckBaglama = Instrument(
    type: InstrumentType.shortNeckBaglama,
    name: 'Kısa Sap Bağlama',
    strings: ['A3', 'A3', 'E4'],
    tunings: {
      'La': [440.00, 440.00, 659.25],
      'Sol': [392.00, 392.00, 587.33],
      'Mi': [329.63, 329.63, 493.88],
      'Re': [293.66, 293.66, 440.00],
    },
  );

  static double calculateCents(double current, double target) {
    return 1200 * (log(current / target) / log(2));
  }
} 