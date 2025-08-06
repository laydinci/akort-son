import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/tuner_provider.dart';
import '../models/instrument.dart';
import 'settings_dialog.dart';

class AppHeader extends StatelessWidget {
  const AppHeader({super.key});

  @override
  Widget build(BuildContext context) {
    final tuner = Provider.of<TunerProvider>(context);
    
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          tuner.currentInstrument.name,
          style: const TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        Row(
          children: [
            IconButton(
              icon: const Icon(Icons.music_note, color: Colors.white),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => AlertDialog(
                    title: const Text('Enstrüman Seç'),
                    content: SingleChildScrollView(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          for (final instrument in Instrument.all)
                            ListTile(
                              title: Text(instrument.name),
                              onTap: () {
                                tuner.setInstrument(instrument);
                                Navigator.pop(context);
                              },
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.settings, color: Colors.white),
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (context) => SettingsDialog(
                    centSensitivity: tuner.centSensitivity,
                    tolerance: tuner.tolerance,
                    noteDisplayMode: tuner.noteDisplayMode,
                    onSensitivityChanged: tuner.setCentSensitivity,
                    onToleranceChanged: tuner.setTolerance,
                    onNoteDisplayModeChanged: tuner.setNoteDisplayMode,
                  ),
                );
              },
            ),
          ],
        ),
      ],
    );
  }
} 