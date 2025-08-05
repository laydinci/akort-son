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
              '${_getNoteNameOnly(tuner.formattedCurrentNote)} (${tuner.currentNote})',
              style: TextStyle(
                fontSize: _getFontSizeForNote(tuner.formattedCurrentNote),
                fontWeight: FontWeight.bold,
                color: tuningColor,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(width: 16),
            Icon(
              Icons.arrow_forward,
              color: Colors.white54,
              size: 32,
            ),
            const SizedBox(width: 16),
            Text(
              _getNoteNameOnly(tuner.formattedTargetNote),
              style: TextStyle(
                fontSize: _getFontSizeForNote(tuner.formattedTargetNote),
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
        const SizedBox(height: 4), // 6'dan 4'e düşürdüm

        // Cent farkı göstergesi
        Text(
          '${centDifference.toStringAsFixed(1)} cents',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.w500,
            color: tuningColor,
          ),
        ),
        const SizedBox(height: 4), // 6'dan 4'e düşürdüm

        // Durum mesajı
        Text(
          statusText,
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: tuningColor,
          ),
        ),
        const SizedBox(height: 2), // 4'ten 2'ye düşürdüm - daire ile arasında daha küçük boşluk

        // Akort göstergesi çemberi - Container ile büyük daire
        Container(
          width: 300,
          height: 300,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [
                tuningColor.withOpacity(0.2),
                tuningColor.withOpacity(0.05),
              ],
            ),
            border: Border.all(
              color: tuningColor.withOpacity(0.4),
              width: 2,
            ),
            boxShadow: [
              BoxShadow(
                color: tuningColor.withOpacity(0.3),
                blurRadius: 30,
                spreadRadius: 5,
              ),
            ],
          ),
          child: Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '${currentFrequency.toStringAsFixed(1)} Hz',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w500,
                    color: Colors.white70,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  statusText,
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: tuningColor,
                  ),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          ),
                 ),
       ],
     );
  }

  // # işaretli notalar için dinamik font boyutu - enstrüman tuner için optimize
  double _getFontSizeForNote(String note) {
    // Eğer nota çift gösterim içeriyorsa (örn: "C (Do)"), font boyutunu küçült
    if (note.contains('(') && note.contains(')')) {
      return 38; // Küçük font boyutu - çift gösterim için
    }
    
    // getNoteNameOnly fonksiyonu sonrası uzun metinleri kontrol et
    final processedNote = _getNoteNameOnly(note);
    if (processedNote.contains('/') || processedNote.length > 3) {
      return 30; // Daha küçük font boyutu - "C#/Do#" gibi # işaretli formatlar için
    }
    
    return 65; // Normal font boyutu - tek nota için (biraz daha küçültüldü)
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
} 