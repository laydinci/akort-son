import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/tuner_provider.dart';

class TunerDisplay extends StatelessWidget {
  const TunerDisplay({super.key});

  @override
  Widget build(BuildContext context) {
    final tuner = Provider.of<TunerProvider>(context);
    final currentFrequency = tuner.currentFrequency;
    final targetFrequency = tuner.targetFrequency;
    final currentNote = tuner.currentNote;
    final targetNote = tuner.currentTuning.notes[tuner.currentStringIndex];
    final tuningColor = tuner.statusColor;
    final statusText = tuner.statusText;
    final centDifference = tuner.centDifference;

    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        // Frekans göstergesi
        Text(
          '${currentFrequency.toStringAsFixed(1)} Hz',
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        const SizedBox(height: 8),

        // Nota göstergesi
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              currentNote,
              style: TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: tuningColor,
              ),
            ),
            const SizedBox(width: 16),
            Icon(
              Icons.arrow_forward,
              color: Colors.white54,
              size: 32,
            ),
            const SizedBox(width: 16),
            Text(
              targetNote,
              style: const TextStyle(
                fontSize: 48,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),

        // Cent farkı göstergesi
        Text(
          '${centDifference.toStringAsFixed(1)} cents',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w500,
            color: tuningColor,
          ),
        ),
        const SizedBox(height: 8),

        // Durum mesajı
        Text(
          statusText,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: tuningColor,
          ),
        ),

        // Akort göstergesi çemberi
        CustomPaint(
          size: const Size(200, 200),
          painter: TunerPainter(
            currentFrequency: currentFrequency,
            targetFrequency: targetFrequency,
            color: tuningColor,
          ),
        ),
      ],
    );
  }
}

class TunerPainter extends CustomPainter {
  final double currentFrequency;
  final double targetFrequency;
  final Color color;

  TunerPainter({
    required this.currentFrequency,
    required this.targetFrequency,
    required this.color,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2;

    // Arka plan çemberi
    final backgroundPaint = Paint()
      ..color = Colors.white24
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4.0;

    canvas.drawCircle(center, radius - 10, backgroundPaint);

    if (currentFrequency > 0) {
      // Akort göstergesi
      final paint = Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.0;

      // Çember yayı çiz
      final rect = Rect.fromCircle(center: center, radius: radius - 10);
      canvas.drawArc(
        rect,
        -3.14 / 2, // Başlangıç açısı (üst orta)
        3.14, // Yarım çember (180 derece)
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(TunerPainter oldDelegate) {
    return oldDelegate.currentFrequency != currentFrequency ||
        oldDelegate.targetFrequency != targetFrequency ||
        oldDelegate.color != color;
  }
} 