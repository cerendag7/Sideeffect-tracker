import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/speech_input.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/screens/body_map_screen.dart';
import 'package:side_effect_tracker/screens/help_screen.dart';
import 'package:side_effect_tracker/screens/settings_screen.dart';
import 'package:side_effect_tracker/utils/date_format.dart';
import 'package:side_effect_tracker/widgets/empty_state.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';
import 'package:side_effect_tracker/widgets/mood_picker.dart';

/// Screen to write a short note, save it with date and time, and list past notes.
class DailyDiaryScreen extends StatefulWidget {
  const DailyDiaryScreen({super.key});

  @override
  State<DailyDiaryScreen> createState() => _DailyDiaryScreenState();
}

class _DailyDiaryScreenState extends State<DailyDiaryScreen> {
  final DiaryStorage _storage = DiaryStorage();
  final TextEditingController _controller = TextEditingController();
  static const int _maxLength = 300;

  List<DiaryEntry> _entries = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEntries(); // Read the saved notes when the screen opens.
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadEntries() async {
    final entries = await _storage.loadEntries();
    if (!mounted) return; // Screen closed before reading finished: do not call setState.
    setState(() {
      _entries = entries;
      _isLoading = false;
    });
  }

  /// Voice note: adds the spoken text to the box. Does not save; the user reads and corrects it first.
  Future<void> _speak() async {
    final String? spoken;
    try {
      spoken = await SpeechInput().listen();
    } on SpeechUnavailable {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Voice input is not available on this device.')));
      return;
    }
    if (spoken == null || spoken.trim().isEmpty || !mounted) return;

    final typed = _controller.text.trim();
    final text = typed.isEmpty ? spoken.trim() : '$typed ${spoken.trim()}';
    final tooLong = text.characters.length > _maxLength;
    _controller.text =
        tooLong ? text.characters.take(_maxLength).toString() : text;
    if (tooLong) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('The note was too long, the end was cut off.')));
    }
  }

  /// Quick symptom buttons: each adds a short sentence to the note (the user can still edit it).
  static const List<(String, String)> _quickPhrases = [
    ('🤕 Headache', 'I have a headache.'),
    ('🤢 Nausea', 'I feel nauseous.'),
    ('😵 Dizziness', 'I feel dizzy.'),
    ('😴 Tiredness', 'I feel very tired.'),
    ('🤒 Stomach pain', 'My stomach hurts.'),
    ('🔴 Skin rash', 'I have a skin rash.'),
  ];

  void _addPhrase(String phrase) {
    final typed = _controller.text.trim();
    final text = typed.isEmpty ? phrase : '$typed $phrase';
    if (text.characters.length > _maxLength) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('The note is too long for another sentence.')));
      return;
    }
    _controller.text = text;
    _controller.selection = TextSelection.collapsed(offset: text.length);
  }

  /// Body map: the user taps a body part and a feeling; the sentence is added to the note.
  Future<void> _openBodyMap() async {
    final sentence = await Navigator.push<String>(
      context,
      MaterialPageRoute<String>(builder: (_) => const BodyMapScreen()),
    );
    if (sentence != null && mounted) _addPhrase(sentence);
  }

  Future<void> _saveNote() async {
    final text = _controller.text.trim();
    if (text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please write a note first.')),
      );
      return;
    }

    final entry = DiaryEntry(text: text, createdAt: DateTime.now());
    setState(() {
      _entries = [entry, ..._entries]; // Newest note on top.
    });
    _controller.clear();
    FocusScope.of(context).unfocus(); // Close the keyboard.

    await _storage.saveEntries(_entries);

    // Automatic check: the live report listens to this signal and checks the new note.
    if (!mounted || !appSettings.autoCheck) return;
    noteSavedSignal.value++;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: const Text('Note saved. Checking it now...'),
      action: SnackBarAction(
        label: 'See report',
        onPressed: () => openTabRequest.value = tabReport,
      ),
    ));
  }

  /// Deletes the chosen note from the list and updates the device storage.
  Future<void> _deleteEntry(DiaryEntry entry) async {
    setState(() {
      _entries = _entries.where((e) => e != entry).toList();
    });
    await _storage.saveEntries(_entries);
  }

  @override
  Widget build(BuildContext context) {
    // One ListView: no overflow on small screens when the keyboard opens.
    return Scaffold(
      appBar: AppBar(
        title: const Text('Daily Diary'),
        actions: const [EmergencyButton(), SettingsButton(), HelpButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Mood', style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          const MoodPicker(),
          const SizedBox(height: 16),
          Text('Tap to add to your note',
              style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final (label, phrase) in _quickPhrases)
                ActionChip(
                  label: Text(label),
                  onPressed: () => _addPhrase(phrase),
                ),
              ActionChip(
                key: const Key('bodyMapButton'),
                avatar: const Icon(Icons.accessibility_new, size: 18),
                label: const Text('Body map'),
                onPressed: _openBodyMap,
              ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            key: const Key('diaryInput'),
            controller: _controller,
            minLines: 2,
            maxLines: 4,
            maxLength: _maxLength,
            decoration: const InputDecoration(
              labelText: 'How do you feel today?',
              border: OutlineInputBorder(),
            ),
          ),
          Wrap(
            alignment: WrapAlignment.end,
            spacing: 12,
            runSpacing: 8,
            children: [
              OutlinedButton.icon(
                key: const Key('voiceNoteButton'),
                onPressed: _speak,
                icon: const Icon(Icons.mic_none),
                label: const Text('Speak'),
              ),
              FilledButton.icon(
                key: const Key('saveNoteButton'),
                onPressed: _saveNote,
                icon: const Icon(Icons.save),
                label: const Text('Save note'),
              ),
            ],
          ),
          const Divider(height: 32),
          ..._buildEntryList(),
        ],
      ),
    );
  }

  List<Widget> _buildEntryList() {
    if (_isLoading) {
      return const [Center(child: CircularProgressIndicator())];
    }
    if (_entries.isEmpty) {
      return const [
        EmptyState(
          icon: Icons.edit_note,
          title: 'No notes yet.',
          message: 'Write how you feel above. Short is fine: '
              'the app checks it for you.',
        ),
      ];
    }
    return [
      for (final entry in _entries)
        Card(
          child: ListTile(
            leading: const Icon(Icons.note_alt_outlined),
            title: Text(entry.text),
            subtitle: Text(formatDateTime(entry.createdAt)),
            trailing: IconButton(
              tooltip: 'Delete note',
              icon: const Icon(Icons.delete_outline),
              onPressed: () => _deleteEntry(entry),
            ),
          ),
        ),
    ];
  }
}
