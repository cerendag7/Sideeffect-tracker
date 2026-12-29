import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/mood_storage.dart';
import 'package:side_effect_tracker/models/mood.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:side_effect_tracker/widgets/illustrations.dart';

/// Five faces on the Home screen; the chosen one is saved for today.
class MoodPicker extends StatefulWidget {
  const MoodPicker({super.key});

  @override
  State<MoodPicker> createState() => _MoodPickerState();
}

class _MoodPickerState extends State<MoodPicker> {
  final MoodStorage _storage = MoodStorage();
  int? _selected;

  @override
  void initState() {
    super.initState();
    MoodStorage.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    MoodStorage.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final mood = await _storage.today();
    if (mounted) setState(() => _selected = mood);
  }

  Future<void> _choose(int index) async {
    setState(() => _selected = index);
    await _storage.setToday(index);
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        for (final (i, mood) in moods.indexed)
          Semantics(
            button: true,
            selected: _selected == i,
            label: mood.label,
            child: InkWell(
              key: Key('mood_$i'),
              customBorder: const CircleBorder(),
              onTap: () => _choose(i),
              child: Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: _selected == i ? AppTheme.coral : Colors.transparent,
                    width: 3,
                  ),
                ),
                // The chosen face is in full colour, the others step back.
                child: Opacity(
                  opacity: _selected == null || _selected == i ? 1 : 0.5,
                  child: MoodFace(index: i, size: 40),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
