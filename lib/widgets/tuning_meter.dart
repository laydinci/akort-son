import 'dart:math';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/tuner_provider.dart';

class TuningMeter extends StatelessWidget {
  final TuningStatus tuningStatus;
  final String note;
  final String statusText;
  final double cents;
  final double frequency;

  const TuningMeter({
    super.key,
    required this.tuningStatus,
    required this.note,
    required this.statusText,
    required this.cents,
    required this.frequency,
  });

  @override
  Widget build(BuildContext context) {
    final screenWidth = MediaQuery.of(context).size.width;
    final meterWidth = screenWidth * 0.8;
    
    // Cent değerini -50 ile +50 arasında sınırla ve yumuşat
    final safeCents = cents.isNaN || cents.isInfinite ? 0.0 : cents;
    final clampedCents = safeCents.clamp(-50.0, 50.0);
    
    // Gösterge rengi ve boyutu
    final indicatorColor = _getIndicatorColor(clampedCents);
    final indicatorWidth = 4.0;
    final indicatorHeight = 30.0;
    
    // Gösterge pozisyonunu hesapla (merkezi referans alarak)
    final centerPosition = meterWidth / 2;
    final maxOffset = (meterWidth - indicatorWidth) / 2;
    final rawPosition = centerPosition + (clampedCents / 50.0) * maxOffset - (indicatorWidth / 2);
    final position = rawPosition.isNaN || rawPosition.isInfinite ? centerPosition : rawPosition;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Frekans ve Cent Göstergesi
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${frequency.toStringAsFixed(1)} Hz',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange,
                ),
              ),
              Text(
                '${safeCents >= 0 ? '+' : ''}${safeCents.toStringAsFixed(1)} cent',
                style: const TextStyle(
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        // Akort Göstergesi
        Container(
          width: meterWidth,
          height: 80,
          child: Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.center,
            children: [
              // Ölçek Çizgileri ve Sayıları
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('-50', style: TextStyle(color: Colors.white54, fontSize: 14)),
                    Text('-25', style: TextStyle(color: Colors.white54, fontSize: 14)),
                    Text('0', style: TextStyle(color: Colors.orange, fontSize: 16, fontWeight: FontWeight.bold)),
                    Text('+25', style: TextStyle(color: Colors.white54, fontSize: 14)),
                    Text('+50', style: TextStyle(color: Colors.white54, fontSize: 14)),
                  ],
                ),
              ),
              // Arka Plan Çizgisi
              Positioned(
                top: 40,
                child: Container(
                  width: meterWidth,
                  height: 3,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(1.5),
                  ),
                ),
              ),
              // Merkez İşareti
              Positioned(
                top: 35,
                left: centerPosition - 1,
                child: Container(
                  width: 2,
                  height: 13,
                  color: Colors.orange,
                ),
              ),
              // Ölçek Çizgileri
              ...List.generate(9, (index) {
                final positions = [-1.0, -0.75, -0.5, -0.25, 0.0, 0.25, 0.5, 0.75, 1.0];
                return Positioned(
                  left: centerPosition + positions[index] * maxOffset,
                  top: 35,
                  child: Container(
                    width: index == 4 ? 2 : 1, // Merkez çizgisi daha kalın
                    height: index == 4 ? 13 : 8,
                    color: index == 4 ? Colors.orange : Colors.white24,
                  ),
                );
              }),
              // Hareketli Gösterge
              AnimatedPositioned(
                duration: const Duration(milliseconds: 100),
                curve: Curves.easeOut,
                left: position.clamp(0.0, meterWidth - indicatorWidth),
                top: 30,
                child: Container(
                  width: indicatorWidth,
                  height: indicatorHeight,
                  decoration: BoxDecoration(
                    color: indicatorColor,
                    borderRadius: BorderRadius.circular(2),
                    boxShadow: [
                      BoxShadow(
                        color: indicatorColor.withOpacity(0.3),
                        blurRadius: 6,
                        spreadRadius: 1,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 40),
        // Nota Göstergesi
        Column(
          children: [
            Text(
              note.isNotEmpty ? note.replaceAll(RegExp(r'\d+'), '') : '',
              style: const TextStyle(
                fontSize: 72,
                fontWeight: FontWeight.bold,
                color: Colors.orange,
              ),
            ),
            if (note.isNotEmpty)
              Text(
                'Oktav ${note.replaceAll(RegExp(r'[A-G]#?'), '')}',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.grey[400],
                ),
              ),
          ],
        ),
        const SizedBox(height: 20),
        // Durum Göstergesi
        Text(
          statusText,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: _getStatusColor(clampedCents),
          ),
        ),
      ],
    );
  }

  Color _getIndicatorColor(double cents) {
    final absCents = cents.abs();
    if (absCents <= 5.0) {
      return Colors.green;
    } else if (absCents <= 20.0) {
      return Colors.yellow;
    } else {
      return Colors.red;
    }
  }

  Color _getStatusColor(double cents) {
    final absCents = cents.abs();
    if (absCents <= 5.0) {
      return Colors.green;
    } else if (absCents <= 20.0) {
      return Colors.yellow;
    } else {
      return Colors.red;
    }
  }
} 