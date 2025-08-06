import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'dart:math' as math;
import '../models/instrument.dart';
import '../providers/tuner_provider.dart';
import '../widgets/string_selector.dart';
import '../widgets/instrument_dialog.dart';
import '../widgets/settings_dialog.dart';
import '../services/tuner_service.dart';

class TunerScreen extends StatefulWidget {
  const TunerScreen({super.key});

  @override
  State<TunerScreen> createState() => _TunerScreenState();
}

class _TunerScreenState extends State<TunerScreen> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    
    // Enstrüman akort ekranı = Manuel mod
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TunerProvider>().setChromaticMode(false);
    });
    
    _pulseController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    )..repeat(reverse: true);
    
    _rotationController = AnimationController(
      duration: const Duration(seconds: 10),
      vsync: this,
    )..repeat();

    _pulseAnimation = Tween<double>(
      begin: 0.8,
      end: 1.2,
    ).animate(CurvedAnimation(
      parent: _pulseController,
      curve: Curves.easeInOut,
    ));

    _rotationAnimation = Tween<double>(
      begin: 0,
      end: 2 * math.pi,
    ).animate(_rotationController);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _rotationController.dispose();
    super.dispose();
  }

  void _showInstrumentDialog(BuildContext context, TunerProvider tunerProvider) {
    showDialog(
      context: context,
      builder: (context) => InstrumentDialog(
        selectedInstrument: tunerProvider.currentInstrument,
        instruments: tunerProvider.instruments,
        onInstrumentSelected: tunerProvider.setInstrument,
      ),
    );
  }

  void _showTuningDialog(BuildContext context, TunerProvider tunerProvider) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.grey[900],
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
        ),
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.6,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.all(24),
                child: Text(
                  'Akort Seç',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 24,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: tunerProvider.currentInstrument.tunings.length,
                  itemBuilder: (context, index) {
                    final tuning = tunerProvider.currentInstrument.tunings[index];
                    final isSelected = tuning.id == tunerProvider.currentTuning.id;
                    return Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: () {
                            tunerProvider.setTuning(tuning);
                            Navigator.of(context).pop();
                          },
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isSelected ? Colors.orange : Colors.grey[800],
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: isSelected ? Colors.orange : Colors.transparent,
                                width: 2,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.library_music,
                                  color: isSelected ? Colors.black : Colors.white,
                                  size: 24,
                                ),
                                const SizedBox(width: 16),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        tuning.name,
                                        style: TextStyle(
                                          color: isSelected ? Colors.black : Colors.white,
                                          fontSize: 18,
                                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                                        ),
                                      ),
                                      Text(
                                        tuning.notes.join(' - '),
                                        style: TextStyle(
                                          color: isSelected ? Colors.black54 : Colors.grey[400],
                                          fontSize: 14,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Icon(
                                    Icons.check_circle,
                                    color: Colors.black,
                                    size: 24,
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(height: 16),
            ],
          ),
        ),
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
    return Consumer<TunerProvider>(
      builder: (context, tunerProvider, child) {
        final isListening = tunerProvider.isListening;
        
        // --- YENİ VE DOĞRU KONTROL MANTIĞI ---
        // Bağlama ve benzeri saz türlerini bir listede toplayalım.
        const baglamaTypes = [
          InstrumentType.baglama,
          InstrumentType.shortNeckBaglama,
          InstrumentType.longNeckBaglama,
        ];
        
        final bool isCurrentInstrumentBaglama = baglamaTypes.contains(tunerProvider.currentInstrument.type);
        // --- BİTTİ ---
        
        return Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF1a1a2e),
                  Color(0xFF16213e),
                  Color(0xFF0f3460),
                  Color(0xFF533483),
                ],
                stops: [0.0, 0.3, 0.7, 1.0],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Modern Header
                  Container(
                    padding: const EdgeInsets.all(20),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.arrow_back, color: Colors.orange),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        const SizedBox(width: 16),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              ShaderMask(
                                shaderCallback: (bounds) => const LinearGradient(
                                  colors: [Colors.orange, Colors.deepOrange],
                                ).createShader(bounds),
                                child: Text(
                                  tunerProvider.currentInstrument.name,
                                  style: const TextStyle(
                                    fontSize: 24,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                              Text(
                                tunerProvider.currentTuning.name,
                                style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey[400],
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(Icons.music_note, color: Colors.orange),
                          onPressed: () => _showInstrumentDialog(context, tunerProvider),
                        ),
                        IconButton(
                          icon: const Icon(Icons.library_music, color: Colors.orange),
                          onPressed: () => _showTuningDialog(context, tunerProvider),
                        ),
              IconButton(
                          icon: const Icon(Icons.settings, color: Colors.orange),
                          onPressed: () => _showSettingsDialog(context, tunerProvider),
                        ),
                      ],
                    ),
                  ),
                  
                  // String Selector
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: StringSelector(
                      strings: tunerProvider.currentTuning.notes, // Orijinal notalar
                      formattedStrings: tunerProvider.formattedStringNotes, // Formatlanmış notalar
                      selectedIndex: tunerProvider.currentStringIndex,
                      onStringSelected: tunerProvider.setCurrentString,
                      // --- YENİ KONTROL BURADA KULLANILIYOR ---
                      isBaglama: isCurrentInstrumentBaglama,
                    ),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // FreeTuner-like Display
                  Expanded(
                    child: _buildFreeTunerDisplay(context, tunerProvider),
                  ),
                  
                  const SizedBox(height: 20),
                  
                  // Start/Stop Button
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    child: Container(
                      width: double.infinity,
                      height: 60,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isListening 
                            ? [Colors.red[600]!, Colors.red[800]!]
                            : [Colors.green[600]!, Colors.green[800]!],
                        ),
                        borderRadius: BorderRadius.circular(30),
                        boxShadow: [
                          BoxShadow(
                            color: (isListening ? Colors.red : Colors.green).withOpacity(0.3),
                            blurRadius: 15,
                            spreadRadius: 2,
              ),
            ],
          ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(30),
                          onTap: () {
                            if (isListening) {
                              tunerProvider.stopListening();
                            } else {
                              tunerProvider.startListening();
                            }
                          },
                          child: Center(
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
            children: [
                                Icon(
                                  isListening ? Icons.stop : Icons.play_arrow,
                                  color: Colors.white,
                                  size: 28,
              ),
                                const SizedBox(width: 12),
                                Text(
                                  isListening ? 'Durdur' : 'Başlat',
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.white,
                                  ),
                                ),
            ],
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildFreeTunerDisplay(BuildContext context, TunerProvider tunerProvider) {
    final frequency = tunerProvider.currentFrequency;
    final note = tunerProvider.formattedCurrentNote; // Formatlanmış notayı kullan
    final isListening = tunerProvider.isListening;
    
    // Eğer dinlemiyor veya frekans yoksa, sessizlik durumu
    if (!isListening || frequency <= 0 || note.isEmpty) {
      return _buildSilentState(context);
    }

    // TunerProvider'dan gelen verileri kullan
    final cents = tunerProvider.centDifference; // Enstrüman tuner'ında hedef tel ile karşılaştırma
    
    // ÇÖZÜM: Provider'dan gelen rengi ve durumu direkt kullan
    final noteAccuracy = NoteAccuracy(
      tunerProvider.statusColor,  // Provider'dan gelen renk
      tunerProvider.tuningStatus == TuningStatus.wrong 
        ? 'Yanlış Tel' 
        : tunerProvider.tuningStatus == TuningStatus.perfect 
          ? 'Mükemmel' 
          : tunerProvider.tuningStatus == TuningStatus.close 
            ? 'Yakın' 
            : 'Uzak'
    );
    
    return _buildTunerDisplay(
      context: context,
      frequency: frequency,
      note: note,
      cents: cents,
      statusText: tunerProvider.statusText,  // Provider'dan gelen metin
      accuracy: noteAccuracy,
    );
  }

  Widget _buildSilentState(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            Colors.grey[900]!.withOpacity(0.3),
            Colors.transparent,
          ],
          stops: const [0.3, 1.0],
        ),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Animasyonlu mikrofon ikonu
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (context, child) {
              return Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.grey[700]!,
                        Colors.grey[900]!,
                      ],
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.3),
                        blurRadius: 20,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.mic_off_rounded,
                    size: 60,
                    color: Colors.grey[400],
                  ),
                ),
          );
            },
          ),
          const SizedBox(height: 40),
          
          // Modern metin tasarımı
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [Colors.grey[400]!, Colors.grey[600]!],
            ).createShader(bounds),
            child: const Text(
              'Ses Bekleniyor',
              style: TextStyle(
                fontSize: 28,
                fontWeight: FontWeight.w300,
                color: Colors.white,
                letterSpacing: 1.2,
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Seçili teli çalın',
            style: TextStyle(
              fontSize: 16,
              color: Colors.grey[500],
              fontWeight: FontWeight.w300,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTunerDisplay({
    required BuildContext context,
    required double frequency,
    required String note,
    required double cents,
    required String statusText,
    required NoteAccuracy accuracy,
  }) {
    final screenWidth = MediaQuery.of(context).size.width;
    final safeCents = cents.isNaN || cents.isInfinite ? 0.0 : cents;
    final clampedCents = safeCents.clamp(-50.0, 50.0);
    
    return Container(
      decoration: BoxDecoration(
        gradient: RadialGradient(
          colors: [
            accuracy.color.withOpacity(0.1),
            Colors.transparent,
          ],
          stops: const [0.3, 1.0],
        ),
      ),
      child: Column(
        // mainAxisAlignment: MainAxisAlignment.center, // Bunu kaldırmak esnekliğe yardımcı olabilir
        // mainAxisSize: MainAxisSize.min, // Bunu kaldırmak esnekliğe yardımcı olabilir
        children: [
          // Frekans göstergesi - modern tasarım
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.black.withOpacity(0.3),
              borderRadius: BorderRadius.circular(25),
              border: Border.all(
                color: Colors.orange.withOpacity(0.3),
                width: 1,
              ),
            ),
            child: ShaderMask(
              shaderCallback: (bounds) => LinearGradient(
                colors: [Colors.orange, Colors.deepOrange],
              ).createShader(bounds),
              child: Text(
                '${frequency.toStringAsFixed(1)} Hz',
                style: const TextStyle(
                  fontSize: 24,
                  fontWeight: FontWeight.w600,
                  color: Colors.white,
                  letterSpacing: 1.0,
                ),
              ),
            ),
          ),
          
          const SizedBox(height: 20),
          
          // ***************************************************************
          // ******** ÇÖZÜM BURADA: Ana göstergeyi Expanded ile sarmak ********
          // ***************************************************************
          Expanded(
            child: AnimatedBuilder(
            animation: _rotationAnimation,
            builder: (context, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  // Dönen arka plan halkası (%50 büyütüldü)
                  Transform.rotate(
                    angle: _rotationAnimation.value,
                    child: Container(
                      width: 300,
                      height: 300,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: accuracy.color.withOpacity(0.2),
                          width: 2,
                        ),
                      ),
                      child: CustomPaint(
                        painter: CircleProgressPainter(
                          progress: (50 + clampedCents) / 100,
                          color: accuracy.color,
                        ),
                      ),
                    ),
                  ),
                  
                  // Merkez nota göstergesi (%36 büyütüldü)
                  Container(
                    width: 240,
                    height: 240,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [
                          accuracy.color.withOpacity(0.2),
                          accuracy.color.withOpacity(0.05),
                        ],
                      ),
                      border: Border.all(
                        color: accuracy.color.withOpacity(0.4),
                        width: 2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: accuracy.color.withOpacity(0.3),
                          blurRadius: 30,
                          spreadRadius: 5,
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        ShaderMask(
                          shaderCallback: (bounds) => LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              accuracy.color,
                              accuracy.color.withOpacity(0.7),
                            ],
                          ).createShader(bounds),
                          child: Text(
                            note.isNotEmpty ? _getNoteNameOnly(note) : '',
                            style: TextStyle(
                              fontSize: _getFontSizeForNote(note), // Dinamik font boyutu
                              fontWeight: FontWeight.bold,
                              color: Colors.white,
                            ),
                            textAlign: TextAlign.center, // Ortalama
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (note.isNotEmpty)
                          Text(
                            // DOĞRU REGEX: Hem diyez (#) hem de bemol (b) karakterlerini siler.
                            'Oktav ${note.replaceAll(RegExp(r'[A-G#b]'), '')}', 
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.grey[400],
                              fontWeight: FontWeight.w300,
                            ),
                          ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
          ),
          
          const SizedBox(height: 20), // 40'tan 20'ye düşürdüm
          
          // Modern cent göstergesi
          _buildModernCentMeter(screenWidth, clampedCents, accuracy),
          
          const SizedBox(height: 15), // 30'dan 15'e düşürdüm
          
          // Cent değeri ve durum
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceEvenly,
            children: [
              _buildInfoCard(
                '${safeCents >= 0 ? '+' : ''}${safeCents.toStringAsFixed(1)}',
                'cent',
                accuracy.color,
              ),
              _buildInfoCard(
                statusText.split(' ')[0],
                statusText.contains(' ') ? statusText.split(' ').skip(1).join(' ') : '',
                accuracy.color,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModernCentMeter(double screenWidth, double clampedCents, NoteAccuracy accuracy) {
    final meterWidth = screenWidth * 0.8;
    // Position hesaplamasını daha güvenli yap - topun dışarı taşmasını engelle
    final maxPosition = (meterWidth / 2) - 20; // 20 = top boyutunun yarısı + güvenlik marjı
    final position = (clampedCents / 50.0) * maxPosition;
    
    return Container(
      width: meterWidth,
      height: 60,
      child: Stack(
        alignment: Alignment.center,
        children: [
          // Arka plan gradient çizgisi
          Container(
            width: meterWidth,
            height: 8,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(4),
              gradient: LinearGradient(
                colors: [
                  Colors.red.withOpacity(0.3),
                  Colors.yellow.withOpacity(0.3),
                  Colors.green.withOpacity(0.5),
                  Colors.yellow.withOpacity(0.3),
                  Colors.red.withOpacity(0.3),
                ],
                stops: const [0.0, 0.3, 0.5, 0.7, 1.0],
              ),
            ),
          ),
          
          // Merkez çizgisi
          Container(
            width: 3,
            height: 30,
            decoration: BoxDecoration(
              color: Colors.orange,
              borderRadius: BorderRadius.circular(1.5),
              boxShadow: [
                BoxShadow(
                  color: Colors.orange.withOpacity(0.5),
                  blurRadius: 8,
                ),
              ],
            ),
          ),
          
          // Hareketli gösterge - dışarı taşmayacak şekilde güvenli pozisyon
          AnimatedPositioned(
            duration: const Duration(milliseconds: 100),
            curve: Curves.easeOut,
            left: (meterWidth / 2) + position - 15,
            child: Container(
              width: 30,
              height: 30,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    accuracy.color,
                    accuracy.color.withOpacity(0.7),
                  ],
                ),
                boxShadow: [
                  BoxShadow(
                    color: accuracy.color.withOpacity(0.6),
                    blurRadius: 15,
                    spreadRadius: 3,
                  ),
                ],
              ),
              child: Icon(
                Icons.circle,
                color: Colors.white,
                size: 12,
              ),
            ),
          ),
          
          // Ölçek işaretleri - sıfır kaldırıldı, merkez çizgisi yetiyor
          Positioned(
            top: 35, // Eski pozisyona geri döndüm
            left: 20, // Sol taraftan 20 piksel içeri
            right: 20, // Sağ taraftan 20 piksel içeri
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('-50', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                Text('-25', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                Text('+25', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
                Text('+50', style: TextStyle(color: Colors.grey[600], fontSize: 12)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoCard(String value, String label, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(15),
        border: Border.all(
          color: color.withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          ShaderMask(
            shaderCallback: (bounds) => LinearGradient(
              colors: [color, color.withOpacity(0.7)],
            ).createShader(bounds),
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
          if (label.isNotEmpty)
            Text(
              label,
              style: TextStyle(
                fontSize: 12,
                color: Colors.grey[400],
                fontWeight: FontWeight.w300,
              ),
            ),
        ],
      ),
    );
  }

  NoteAccuracy _getNoteAccuracy(double cents) {
    final absCents = cents.abs();
    if (absCents <= 5.0) {
      return NoteAccuracy(Colors.green, 'Mükemmel');
    } else if (absCents <= 15.0) {
      return NoteAccuracy(Colors.yellow, 'Yakın');
    } else if (absCents <= 30.0) {
      return NoteAccuracy(Colors.orange, 'Uzak');
    } else {
      return NoteAccuracy(Colors.red, 'Çok Uzak');
    }
  }

  String _getStatusText(double cents) {
    final absCents = cents.abs();
    if (absCents <= 5.0) {
      return 'Mükemmel Akort';
    } else if (absCents <= 15.0) {
      return cents > 0 ? 'Biraz Tiz' : 'Biraz Pes';
    } else if (absCents <= 30.0) {
      return cents > 0 ? 'Çok Tiz' : 'Çok Pes';
    } else {
      return cents > 0 ? 'Aşırı Tiz' : 'Aşırı Pes';
    }
  }

  String _getNoteNameOnly(String note) {
    // Eğer nota çift gösterim içeriyorsa (örn: "C (Do)"), kısa format kullan
    if (note.contains('(') && note.contains(')')) {
      // "C (Do)" -> "C/Do" gibi daha kısa format
      final parts = note.split('(');
      if (parts.length == 2) {
        final englishPart = parts[0].trim().replaceAll(RegExp(r'\d+'), '');
        final turkishPart = parts[1].replaceAll(')', '').trim();
        return '$englishPart/$turkishPart';
      }
    }
    
    // Sadece rakamları kaldır, diğer karakterleri (# dahil) tut
    return note.replaceAll(RegExp(r'\d+'), '');
  }

  double _getFontSizeForNote(String note) {
    // Eğer nota çift gösterim içeriyorsa (örn: "C (Do)"), font boyutunu küçült
    if (note.contains('(') && note.contains(')')) {
      return 38; // Küçük font boyutu - çift gösterim için
    }
    
    // getNoteNameOnly fonksiyonu sonrası uzun metinleri kontrol et
    final processedNote = _getNoteNameOnly(note);
    if (processedNote.contains('/') || processedNote.length > 3) {
      return 30; // Küçük font boyutu - "C#/Do#" gibi # işaretli formatlar için
    }
    
    return 60; // Normal font boyutu - tek nota için
  }
}

// Özel painter sınıfı - dairesel progress göstergesi
class CircleProgressPainter extends CustomPainter {
  final double progress;
  final Color color;

  CircleProgressPainter({required this.progress, required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color.withOpacity(0.3)
      ..strokeWidth = 3
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 10;

    // Arka plan çemberi
    canvas.drawCircle(center, radius, paint);

    // Progress çemberi
    paint.color = color;
    paint.strokeWidth = 4;
    
    final sweepAngle = 2 * math.pi * progress;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      sweepAngle,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => true;
}

class NoteAccuracy {
  final Color color;
  final String level;
  
  NoteAccuracy(this.color, this.level);
}

// Özel painter sınıfı - cent göstergesi
class CentMeterPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.white.withOpacity(0.2)
      ..strokeWidth = 1;

    final width = size.width;
    final height = size.height;
    final centerX = width / 2;

    // Merkez çizgisi
    canvas.drawLine(
      Offset(centerX, 10),
      Offset(centerX, height - 10),
      paint..color = Colors.orange,
    );

    // Yan çizgiler
    for (int i = 1; i <= 5; i++) {
      final x1 = centerX - (width / 10) * i;
      final x2 = centerX + (width / 10) * i;
      
      canvas.drawLine(
        Offset(x1, 15),
        Offset(x1, height - 15),
        paint..color = Colors.white.withOpacity(0.3),
      );
      
      canvas.drawLine(
        Offset(x2, 15),
        Offset(x2, height - 15),
        paint..color = Colors.white.withOpacity(0.3),
    );
  }
  }

  @override
  bool shouldRepaint(CustomPainter oldDelegate) => false;
} 