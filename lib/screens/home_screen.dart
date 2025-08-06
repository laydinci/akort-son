import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/instrument.dart';
import '../providers/tuner_provider.dart';
import '../widgets/tuning_meter.dart';
import '../widgets/settings_dialog.dart';
import '../widgets/instrument_dialog.dart';
import 'tuner_screen.dart';
import '../widgets/free_tuner.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();
    // Uygulama başladığında tuner'ı başlat
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<TunerProvider>();
      provider.setChromaticMode(true); // Ana sayfa = Kromatik mod
      provider.startTuning();
    });
  }

  void _showInstrumentDialog(BuildContext context, TunerProvider tunerProvider) {
    showDialog(
      context: context,
      builder: (context) => InstrumentDialog(
        selectedInstrument: tunerProvider.currentInstrument,
        instruments: Instrument.all,
        onInstrumentSelected: tunerProvider.setInstrument,
      ),
    );
  }

  void _showSettingsDialog(BuildContext context, TunerProvider tunerProvider) {
    showDialog(
      context: context,
      builder: (context) => SettingsDialog(
        centSensitivity: tunerProvider.centSensitivity,
        tolerance: tunerProvider.tolerance,
        noteDisplayMode: tunerProvider.noteDisplayMode,
        onSensitivityChanged: tunerProvider.setCentSensitivity,
        onToleranceChanged: tunerProvider.setTolerance,
        onNoteDisplayModeChanged: tunerProvider.setNoteDisplayMode,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF0A0A0A),
              Color(0xFF1A1A1A),
              Color(0xFF2A2A2A),
            ],
            stops: [0.0, 0.5, 1.0],
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              // Modern AppBar
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.black.withOpacity(0.3),
                      Colors.transparent,
                    ],
                  ),
                  border: Border(
                    bottom: BorderSide(
                      color: Colors.orange.withOpacity(0.2),
                      width: 1,
                    ),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Logo ve başlık
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            gradient: LinearGradient(
                              colors: [Colors.orange, Colors.deepOrange],
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.orange.withOpacity(0.3),
                                blurRadius: 8,
                                spreadRadius: 2,
                              ),
                            ],
                          ),
                          child: const Icon(
                            Icons.music_note,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                        const SizedBox(width: 16),
                        ShaderMask(
                          shaderCallback: (bounds) => const LinearGradient(
                            colors: [Colors.orange, Colors.deepOrange],
                          ).createShader(bounds),
                          child: const Text(
                            'Akort',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                    
                    // Ayarlar butonu
                    Container(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.black.withOpacity(0.2),
                        border: Border.all(
                          color: Colors.orange.withOpacity(0.3),
                          width: 1,
                        ),
                      ),
                      child: IconButton(
                        icon: const Icon(Icons.settings, color: Colors.orange),
                        onPressed: () {
                          showDialog(
                            context: context,
                            builder: (context) => Consumer<TunerProvider>(
                              builder: (context, tunerProvider, child) => SettingsDialog(
                                centSensitivity: tunerProvider.centSensitivity,
                                tolerance: tunerProvider.tolerance,
                                noteDisplayMode: tunerProvider.noteDisplayMode,
                                onSensitivityChanged: tunerProvider.setCentSensitivity,
                                onToleranceChanged: tunerProvider.setTolerance,
                                onNoteDisplayModeChanged: tunerProvider.setNoteDisplayMode,
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ],
                ),
              ),
              
              // Ana Tuner Alanı
              Expanded(
                flex: 3,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(24),
                  child: const FreeTuner(),
                ),
              ),
              
              // Alt Butonlar ve Bilgi
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.black.withOpacity(0.2),
                    ],
                  ),
                ),
                child: Column(
                  children: [
                    // Enstrüman Akort Butonu
                    Container(
                      width: double.infinity,
                      height: 60,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Colors.orange, Colors.deepOrange],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.orange.withOpacity(0.4),
                            blurRadius: 15,
                            spreadRadius: 2,
                            offset: const Offset(0, 5),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => const TunerScreen(),
                            ),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          foregroundColor: Colors.white,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(20),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.music_note_rounded, size: 28),
                            SizedBox(width: 12),
                            Text(
                              'Enstrüman Akort',
                              style: TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w600,
                                letterSpacing: 0.5,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    
                    const SizedBox(height: 20),
                    
                    // Bilgi Metni
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.black.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(15),
                        border: Border.all(
                          color: Colors.orange.withOpacity(0.2),
                          width: 1,
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.info_outline,
                            color: Colors.orange.withOpacity(0.7),
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              'Herhangi bir nota çalın ve doğruluğunu görün',
                              style: TextStyle(
                                fontSize: 14,
                                color: Colors.grey[400],
                                fontWeight: FontWeight.w300,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],
                      ),
                    ),
                    
                    const SizedBox(height: 8),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Color _getTuningColor(TuningStatus status) {
    switch (status) {
      case TuningStatus.perfect:
        return Colors.green;
      case TuningStatus.close:
        return Colors.yellow;
      case TuningStatus.far:
        return Colors.red;
      case TuningStatus.wrong:
        return Colors.red;
      case TuningStatus.unknown:
        return Colors.white24;
    }
  }
} 