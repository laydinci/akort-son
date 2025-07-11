import 'package:flutter/material.dart';

class StringSelector extends StatelessWidget {
  final List<String> strings;
  final List<String>? formattedStrings; // Formatlanmış notalar için
  final int selectedIndex;
  final Function(int) onStringSelected;
  final bool isBaglama; // Bağlama için özel görünüm

  const StringSelector({
    super.key,
    required this.strings,
    this.formattedStrings,
    required this.selectedIndex,
    required this.onStringSelected,
    this.isBaglama = false,
  });

  @override
  Widget build(BuildContext context) {
    // Bağlama için tel grupları gösterimi
    if (isBaglama && strings.length == 6) {
      return _buildBaglamaStringSelector();
    }
    
    // Normal tel seçici
    return _buildNormalStringSelector();
  }

  Widget _buildBaglamaStringSelector() {
    return Container(
      height: 70, // 80'den 70'e düşürdüm
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: [
          // Alt teller (en kalın) - EN SOLDA
          _buildStringGroup(
            'Alt Teller',
            [0, 1],
            0,
          ),
          // Orta teller - ORTADA
          _buildStringGroup(
            'Orta Teller',
            [2, 3],
            1,
          ),
          // Üst teller (en ince) - EN SAĞDA
          _buildStringGroup(
            'Üst Teller',
            [4, 5],
            2,
          ),
        ],
      ),
    );
  }

  Widget _buildStringGroup(String title, List<int> stringIndices, int groupIndex) {
    final isGroupSelected = stringIndices.contains(selectedIndex);
    
    // Formatlanmış nota varsa onu kullan, yoksa sadece harfi al
    final groupNote = formattedStrings != null && formattedStrings!.isNotEmpty
        ? formattedStrings![stringIndices.first].replaceAll(RegExp(r'\d+'), '')
        : strings[stringIndices.first].replaceAll(RegExp(r'\d+'), '');
    
    // Font boyutunu nota uzunluğuna göre ayarla
    final fontSize = _getFontSizeForGroupNote(groupNote);
    
    return GestureDetector(
      onTap: () => onStringSelected(stringIndices.first),
      child: Container(
        width: 75, // 80'den 75'e düşürdüm
        padding: const EdgeInsets.all(6), // 8'den 6'ya düşürdüm
        decoration: BoxDecoration(
          color: isGroupSelected ? Colors.orange : Colors.white24,
          borderRadius: BorderRadius.circular(10), // 12'den 10'a düşürdüm
          border: Border.all(
            color: isGroupSelected ? Colors.orange : Colors.grey.withOpacity(0.3),
            width: 2,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(
              title,
              style: TextStyle(
                color: isGroupSelected ? Colors.black : Colors.grey[400],
                fontSize: 9, // 10'dan 9'a düşürdüm
                fontWeight: FontWeight.bold,
              ),
              overflow: TextOverflow.ellipsis, // Overflow koruması
            ),
            const SizedBox(height: 2), // 4'ten 2'ye düşürdüm
            Flexible( // Text overflow için Flexible ekledim
              child: Text(
                groupNote,
                style: TextStyle(
                  color: isGroupSelected ? Colors.black : Colors.white,
                  fontSize: fontSize, // Dinamik font boyutu
                  fontWeight: FontWeight.bold,
                ),
                overflow: TextOverflow.ellipsis,
                maxLines: 1,
                textAlign: TextAlign.center,
              ),
            ),
            Text(
              '${stringIndices.length} tel',
              style: TextStyle(
                color: isGroupSelected ? Colors.black : Colors.grey[400],
                fontSize: 8, // 10'dan 8'e düşürdüm
              ),
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  double _getFontSizeForGroupNote(String note) {
    // Eğer nota çift gösterim içeriyorsa (örn: "C (Do)"), font boyutunu küçült
    if (note.contains('(') && note.contains(')')) {
      return 10; // Küçük font boyutu - çift gösterim için
    }
    
    // "/" içeren formatları kontrol et (örn: "C/Do")
    if (note.contains('/') || note.length > 3) {
      return 10; // Küçük font boyutu - "C/Do" gibi formatlar için
    }
    
    return 14; // Normal font boyutu - tek nota için (16'dan 14'e küçülttüm)
  }

  Widget _buildNormalStringSelector() {
    return Container(
      height: 55, // 60'dan 55'e düşürdüm
      margin: const EdgeInsets.symmetric(horizontal: 16),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: strings.length,
        itemBuilder: (context, index) {
          // Index 0 = en alttaki tel (sol taraf), son index = en üstteki tel (sağ taraf)
          final isSelected = index == selectedIndex;
          
          // Formatlanmış nota varsa onu kullan, yoksa orijinal notayı al
          final displayNote = formattedStrings != null && formattedStrings!.isNotEmpty
              ? formattedStrings![index]
              : strings[index];
          
          // Font boyutunu nota uzunluğuna göre ayarla
          final fontSize = _getFontSizeForNote(displayNote);
          
          return GestureDetector(
            onTap: () => onStringSelected(index),
            child: Container(
              width: 65, // 50'den 65'e artırdım
              margin: const EdgeInsets.symmetric(horizontal: 2), // 4'ten 2'ye azalttım
              decoration: BoxDecoration(
                color: isSelected ? Colors.orange : Colors.white24,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Center(
                child: Text(
                  displayNote, // Fiziksel pozisyon: alttan üste (soldan sağa)
                  style: TextStyle(
                    color: isSelected ? Colors.black : Colors.white,
                    fontSize: fontSize, // Dinamik font boyutu
                    fontWeight: FontWeight.bold,
                  ),
                  overflow: TextOverflow.ellipsis, // Overflow koruması
                  maxLines: 1,
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  double _getFontSizeForNote(String note) {
    // Eğer nota çift gösterim içeriyorsa (örn: "C4 (Do)"), font boyutunu küçült
    if (note.contains('(') && note.contains(')')) {
      return 9; // Çok küçük font boyutu - çift gösterim için
    }
    
    // "/" içeren formatları kontrol et (örn: "C/Do")
    if (note.contains('/') || note.length > 4) {
      return 9; // Çok küçük font boyutu - "C/Do" gibi formatlar için
    }
    
    return 12; // Normal font boyutu - tek nota için (14'ten 12'ye küçülttüm)
  }
} 