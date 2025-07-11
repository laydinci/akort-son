import 'package:flutter/material.dart';
import '../providers/tuner_provider.dart';

class SettingsDialog extends StatefulWidget {
  final String selectedNote;
  final double centSensitivity;
  final NoteDisplayMode noteDisplayMode;
  final Function(String) onNoteSelected;
  final Function(double) onSensitivityChanged;
  final Function(NoteDisplayMode) onNoteDisplayModeChanged;

  const SettingsDialog({
    super.key,
    required this.selectedNote,
    required this.centSensitivity,
    required this.noteDisplayMode,
    required this.onNoteSelected,
    required this.onSensitivityChanged,
    required this.onNoteDisplayModeChanged,
  });

  @override
  State<SettingsDialog> createState() => _SettingsDialogState();
}

class _SettingsDialogState extends State<SettingsDialog> {
  late String _selectedNote;
  late double _centSensitivity;
  late NoteDisplayMode _noteDisplayMode;

  @override
  void initState() {
    super.initState();
    _selectedNote = widget.selectedNote;
    _centSensitivity = widget.centSensitivity;
    _noteDisplayMode = widget.noteDisplayMode;
  }

  @override
  Widget build(BuildContext context) {
    const notes = ['C', 'C#', 'D', 'D#', 'E', 'F', 'F#', 'G', 'G#', 'A', 'A#', 'B'];

    return Dialog(
      backgroundColor: Colors.grey[900],
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
            // Başlık
            Row(
              children: [
                Icon(
                  Icons.settings,
                  color: Colors.orange,
                  size: 32,
                ),
                const SizedBox(width: 12),
                Text(
                  'Ayarlar',
                style: TextStyle(
                    fontSize: 28,
                  fontWeight: FontWeight.bold,
                    color: Colors.orange,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 32),
            
            // Scrollable içerik
            Flexible(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Karar Sesi Seçimi
                    Text(
                      'Karar Sesi',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(12),
              ),
              child: GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 4,
                  childAspectRatio: 1.2,
                  crossAxisSpacing: 8,
                  mainAxisSpacing: 8,
                ),
                itemCount: notes.length,
                itemBuilder: (context, index) {
                  final note = notes[index];
                  final isSelected = note == _selectedNote;
                  
                  return GestureDetector(
                    onTap: () {
                      setState(() {
                        _selectedNote = note;
                      });
                      widget.onNoteSelected(note);
                    },
                    child: Container(
                      decoration: BoxDecoration(
                        color: isSelected ? Colors.orange : Colors.grey[700],
                        borderRadius: BorderRadius.circular(8),
                        border: isSelected 
                          ? Border.all(color: Colors.orange, width: 2)
                          : null,
                      ),
                      child: Center(
                        child: Text(
                          note,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.black : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Cent Hassasiyeti
            Text(
              'Cent Hassasiyeti',
                style: TextStyle(
                fontSize: 20,
                  fontWeight: FontWeight.bold,
                color: Colors.white,
                ),
              ),
              const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Hassasiyet: ${_centSensitivity.toInt()} cent',
                          style: TextStyle(
                            fontSize: 16,
                            color: Colors.white,
              ),
                        ),
          ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: _getSensitivityColor(),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Text(
                          _getSensitivityText(),
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Slider(
                    value: _centSensitivity,
                    min: 2.0,
                    max: 20.0,
                    divisions: 18,
                    activeColor: Colors.orange,
                    inactiveColor: Colors.grey[600],
                    onChanged: (value) {
                      setState(() {
                        _centSensitivity = value;
                      });
                      widget.onSensitivityChanged(value);
                    },
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
                      Flexible(child: Text('Çok Hassas', style: TextStyle(color: Colors.grey[400], fontSize: 10))),
                      Flexible(child: Text('Normal', style: TextStyle(color: Colors.grey[400], fontSize: 10))),
                      Flexible(child: Text('Toleranslı', style: TextStyle(color: Colors.grey[400], fontSize: 10))),
                    ],
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Nota Gösterim Modu
            Text(
              'Nota Gösterimi',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[800],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _buildNoteDisplayOption(
                    NoteDisplayMode.english,
                    'İngilizce',
                    'C, D, E, F, G, A, B',
                  ),
                  const SizedBox(height: 8),
                  _buildNoteDisplayOption(
                    NoteDisplayMode.turkish,
                    'Türkçe',
                    'Do, Re, Mi, Fa, Sol, La, Si',
                  ),
                  const SizedBox(height: 8),
                  _buildNoteDisplayOption(
                    NoteDisplayMode.both,
                    'Her İkisi',
                    'C (Do), D (Re), E (Mi)...',
                  ),
                ],
              ),
            ),
            
            const SizedBox(height: 32),
            
            // Kapat butonu
            Container(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () => Navigator.of(context).pop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.black,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: const Text(
                  'Tamam',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Color _getSensitivityColor() {
    if (_centSensitivity <= 5) return Colors.red;
    if (_centSensitivity <= 10) return Colors.orange;
    if (_centSensitivity <= 15) return Colors.yellow;
    return Colors.green;
  }

  String _getSensitivityText() {
    if (_centSensitivity <= 5) return 'Çok Hassas';
    if (_centSensitivity <= 10) return 'Hassas';
    if (_centSensitivity <= 15) return 'Normal';
    return 'Toleranslı';
  }

  Widget _buildNoteDisplayOption(NoteDisplayMode mode, String label, String notes) {
    final isSelected = _noteDisplayMode == mode;
    return GestureDetector(
      onTap: () {
        setState(() {
          _noteDisplayMode = mode;
        });
        widget.onNoteDisplayModeChanged(mode);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 16),
        decoration: BoxDecoration(
          color: isSelected ? Colors.orange : Colors.grey[700],
          borderRadius: BorderRadius.circular(12),
          border: isSelected ? Border.all(color: Colors.orange, width: 2) : null,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isSelected ? Colors.black : Colors.white,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              notes,
              style: TextStyle(
                fontSize: 14,
                color: isSelected ? Colors.black : Colors.grey[400],
              ),
            ),
          ],
        ),
      ),
    );
  }
} 