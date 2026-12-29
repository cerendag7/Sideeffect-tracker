import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/speech_input.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/screens/body_map_screen.dart';
import 'package:side_effect_tracker/utils/date_format.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:side_effect_tracker/widgets/empty_state.dart';
import 'package:side_effect_tracker/widgets/page_header.dart';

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
    ('Headache', 'I have a headache.'),
    ('Nausea', 'I feel nauseous.'),
    ('Dizziness', 'I feel dizzy.'),
    ('Tiredness', 'I feel very tired.'),
    ('Stomach pain', 'My stomach hurts.'),
    ('Skin rash', 'I have a skin rash.'),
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
      body: ListView(
        padding: const EdgeInsets.only(bottom: 20),
        children: [
          // Writing comes first; everything else helps to write.
          PageHeader(
            title: 'How was your day?',
            subtitle: 'Short is fine.',
            child: Column(
              children: [
                TextField(
                  key: const Key('diaryInput'),
                  controller: _controller,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: _maxLength,
                  decoration: const InputDecoration(
                    hintText: 'How do you feel today?',
                    filled: false,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                  ),
                ),
                Row(
                  children: [
                    IconButton(
                      key: const Key('voiceNoteButton'),
                      tooltip: 'Speak',
                      icon: const Icon(Icons.mic_none),
                      onPressed: _speak,
                    ),
                    IconButton(
                      key: const Key('bodyMapButton'),
                      tooltip: 'Body map',
                      icon: const Icon(Icons.accessibility_new),
                      onPressed: _openBodyMap,
                    ),
                    const Spacer(),
                    FilledButton(
                      key: const Key('saveNoteButton'),
                      style: AppTheme.mainButton,
                      onPressed: _saveNote,
                      child: const Text('Save note'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Tap to add a symptom',
                    style: Theme.of(context).textTheme.bodySmall),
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
                  ],
                ),
                const SizedBox(height: 16),
              ],
            ),
          ),
          for (final item in _buildEntryList())
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: item,
            ),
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
    final theme = Theme.of(context);
    return [
      Text('Past notes', style: theme.textTheme.titleMedium),
      const SizedBox(height: 4),
      for (final entry in _entries)
        Card(
          child: ListTile(
            contentPadding: const EdgeInsets.fromLTRB(16, 4, 4, 4),
            title: Text(entry.text),
            subtitle: Text(formatDateTime(entry.createdAt)),
            trailing: IconButton(
              tooltip: 'Delete note',
              icon: Icon(Icons.close, size: 20, color: theme.colorScheme.outline),
              onPressed: () => _deleteEntry(entry),
            ),
          ),
        ),
    ];
  }
}
