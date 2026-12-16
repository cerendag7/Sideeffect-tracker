import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/utils/date_format.dart';

/// Kısa not yazma, tarih/saatle kaydetme ve geçmiş notları listeleme ekranı.
class DailyDiaryScreen extends StatefulWidget {
  const DailyDiaryScreen({super.key});

  @override
  State<DailyDiaryScreen> createState() => _DailyDiaryScreenState();
}

class _DailyDiaryScreenState extends State<DailyDiaryScreen> {
  final DiaryStorage _storage = DiaryStorage();
  final TextEditingController _controller = TextEditingController();

  List<DiaryEntry> _entries = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadEntries(); // Ekran ilk açıldığında kayıtlı notları cihazdan oku.
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadEntries() async {
    final entries = await _storage.loadEntries();
    if (!mounted) return; // Okuma bitmeden ekran kapandıysa setState yapma.
    setState(() {
      _entries = entries;
      _isLoading = false;
    });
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
      _entries = [entry, ..._entries]; // En yeni not en üstte.
    });
    _controller.clear();
    FocusScope.of(context).unfocus(); // Klavyeyi kapat.

    await _storage.saveEntries(_entries);
  }

  /// Seçilen notu listeden siler ve cihazdaki kaydı günceller.
  Future<void> _deleteEntry(DiaryEntry entry) async {
    setState(() {
      _entries = _entries.where((e) => e != entry).toList();
    });
    await _storage.saveEntries(_entries);
  }

  @override
  Widget build(BuildContext context) {
    // Tek bir ListView: klavye açılınca küçük ekranda taşma (overflow) olmaz.
    return Scaffold(
      appBar: AppBar(title: const Text('Daily Diary')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            key: const Key('diaryInput'),
            controller: _controller,
            minLines: 2,
            maxLines: 4,
            maxLength: 300,
            decoration: const InputDecoration(
              labelText: 'How do you feel today?',
              border: OutlineInputBorder(),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: FilledButton.icon(
              key: const Key('saveNoteButton'),
              onPressed: _saveNote,
              icon: const Icon(Icons.save),
              label: const Text('Save note'),
            ),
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
      return const [Center(child: Text('No notes yet.'))];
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
