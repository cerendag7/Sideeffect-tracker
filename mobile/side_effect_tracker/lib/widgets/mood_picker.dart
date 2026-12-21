import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/mood_storage.dart';
import 'package:side_effect_tracker/models/mood.dart';

/// Five emoji faces; the chosen one is saved for today.
/// The Home screen and the Diary show the same choice.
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
    final colors = Theme.of(context).colorScheme;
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
              borderRadius: BorderRadius.circular(24),
              onTap: () => _choose(i),
              child: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _selected == i ? colors.primaryContainer : null,
                  border: Border.all(
                    color: _selected == i ? colors.primary : Colors.transparent,
                    width: 2,
                  ),
                ),
                child: Text(mood.emoji, style: const TextStyle(fontSize: 28)),
              ),
            ),
          ),
      ],
    );
  }
}
