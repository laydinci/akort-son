import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/tuner_provider.dart';
import '../services/tuner_service.dart';
import 'dart:math' as math;

// Ana ekran için serbest tuner widget'ı
class FreeTuner extends StatefulWidget {
  const FreeTuner({super.key});

  @override
  State<FreeTuner> createState() => _FreeTunerState();
}

class _FreeTunerState extends State<FreeTuner> with TickerProviderStateMixin {
  late AnimationController _pulseController;
  late AnimationController _rotationController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _rotationAnimation;

  @override
  void initState() {
    super.initState();
    
    // FreeTuner her zaman kromatik modda çalışmalı
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<TunerProvider>().setChromaticMode(true);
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

  @override
  Widget build(BuildContext context) {
    return Consumer<TunerProvider>(
      builder: (context, tunerProvider, child) {
        // ✅ NULL SAFETY CHECKS
        final frequency = tunerProvider.currentFrequency ?? 0.0;
        final note = tunerProvider.formattedCurrentNote ?? ''; // Formatlanmış notayı kullan
        
        // Eğer frekans yoksa, sessizlik durumu
        if (frequency <= 0 || note.isEmpty) {
          return _buildSilentState(context);
        }

        // TunerProvider'dan gelen verileri kullan
        final cents = tunerProvider.centDifference;
        
        // ÇÖZÜM: Provider'dan gelen rengi ve durumu direkt kullan
        final NoteAccuracy noteAccuracy;
        final String statusText;
        
        // FreeTuner her zaman kromatik modda çalışır, 
        // bu yüzden yanlış tel durumu olmaz
        // Ama yine de provider'dan gelen değerleri kullanalım
        if (tunerProvider.tuningStatus == TuningStatus.unknown) {
          // Eğer durum bilinmiyorsa, cent'e göre hesapla
          noteAccuracy = _getNoteAccuracy(cents);
          statusText = _getStatusText(cents);
        } else {
          // Provider'dan gelen renk ve durumu kullan
          noteAccuracy = NoteAccuracy(
            tunerProvider.statusColor,
            tunerProvider.tuningStatus == TuningStatus.perfect 
              ? 'Mükemmel' 
              : tunerProvider.tuningStatus == TuningStatus.close 
                ? 'Yakın' 
                : tunerProvider.tuningStatus == TuningStatus.far
                  ? 'Uzak'
                  : 'Çok Uzak'
          );
          statusText = tunerProvider.statusText.isNotEmpty 
            ? tunerProvider.statusText 
            : _getStatusText(cents);
        }
        
        return _buildTunerDisplay(
          context: context,
          frequency: frequency,
          note: note,
          cents: cents,
          statusText: statusText,
          accuracy: noteAccuracy,
        );
      },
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
          const SizedBox(height: 25), // 40'tan 25'e düşürdüm
          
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
          const SizedBox(height: 12), // 16'dan 12'ye düşürdüm
          Text(
            'Enstrümanınızı çalın',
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
        mainAxisAlignment: MainAxisAlignment.center,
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
          
          const SizedBox(height: 25), // 40'tan 25'e düşürdüm
          
          // Ana nota göstergesi - büyük ve etkileyici
          AnimatedBuilder(
            animation: _rotationAnimation,
            builder: (context, child) {
              return Stack(
                alignment: Alignment.center,
                children: [
                  // Dönen arka plan halkası (%25 büyütüldü)
                  Transform.rotate(
                    angle: _rotationAnimation.value,
                    child: Container(
                      width: 250,
                      height: 250,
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
                  
                  // Merkez nota göstergesi (%25 büyütüldü)
                  Container(
                    width: 200,
                    height: 200,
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
                            'Oktav ${_getOctaveNumber(note)}',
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
          
          const SizedBox(height: 18), // 25'ten 18'e düşürdüm - UI hatası için
          
          // Modern cent göstergesi
          _buildModernCentMeter(screenWidth, clampedCents, accuracy),
          
          const SizedBox(height: 15), // 18'den 15'e düşürdüm - UI hatası için
          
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
      return 46; // Küçük font boyutu - çift gösterim için
    }
    
    // getNoteNameOnly fonksiyonu sonrası uzun metinleri kontrol et
    final processedNote = _getNoteNameOnly(note);
    if (processedNote.contains('/') || processedNote.length > 3) {
      return 38; // Daha küçük font boyutu - "C#/Do#" gibi # işaretli formatlar için
    }
    
    return 78; // Normal font boyutu - tek nota için
  }

  String _getOctaveNumber(String note) {
    final match = RegExp(r'\d+').firstMatch(note);
    if (match != null) {
      return match.group(0)!;
    }
    return '';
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