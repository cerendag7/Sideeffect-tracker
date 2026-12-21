import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/check_history_storage.dart';
import 'package:side_effect_tracker/data/diary_storage.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/document_builder.dart';
import 'package:side_effect_tracker/logic/pdf_share.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/screens/profile_screen.dart';
import 'package:side_effect_tracker/screens/safety_screen.dart';
import 'package:side_effect_tracker/screens/stock_screen.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';

/// Reports and tools: the doctor's PDF, the emergency card, medicine stock and the safety check.
/// The PDFs are made by the backend from what the app sends; the server stores nothing.
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportsScreenState extends State<ReportsScreen> {
  String? _busy; // "doctor" or "card" while a PDF is being made.
  String? _error;

  Future<void> _makeDoctorPdf() async {
    final medicines = await MedicineStorage().loadMedicines();
    if (medicines.isEmpty) {
      setState(() => _error = 'Add at least one medicine first (Medicines tab).');
      return;
    }
    final entries = await DiaryStorage().loadEntries();
    final records = await CheckHistoryStorage().load();
    final body = doctorReportBody(
      profile: appProfile,
      medicines: medicines,
      entries: entries,
      records: records,
    );
    await _run('doctor', () => widget.api.doctorReportPdf(body),
        'sidetrace-doctor-report.pdf');
  }

  Future<void> _makeCardPdf() async {
    final medicines = await MedicineStorage().loadMedicines();
    final body = emergencyCardBody(profile: appProfile, medicines: medicines);
    await _run('card', () => widget.api.emergencyCardPdf(body),
        'sidetrace-emergency-card.pdf');
  }

  Future<void> _run(String kind, Future<dynamic> Function() make, String file) async {
    setState(() {
      _busy = kind;
      _error = null;
    });
    try {
      final pdf = await make();
      if (!mounted) return;
      await pdfShare.show(pdf, file);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'The PDF could not be opened on this phone.');
    }
    if (mounted) setState(() => _busy = null);
  }

  void _open(Widget screen) => Navigator.push(
        context,
        MaterialPageRoute<void>(builder: (_) => screen),
      );

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & tools'),
        actions: const [EmergencyButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _ToolCard(
            icon: Icons.picture_as_pdf_outlined,
            title: 'Report for my doctor',
            text: 'A PDF with your medicines, the symptoms you noted, which '
                'ones are known side effects, safety warnings and your diary. '
                'Your notes go to the server only to make the PDF; nothing '
                'is stored there.',
            button: FilledButton.icon(
              key: const Key('doctorPdfButton'),
              onPressed: _busy == null ? _makeDoctorPdf : null,
              icon: const Icon(Icons.description_outlined),
              label: Text(_busy == 'doctor' ? 'Making the PDF...' : 'Make the PDF'),
            ),
          ),
          _ToolCard(
            icon: Icons.badge_outlined,
            title: 'Emergency card',
            text: 'A small card with your name, blood type, allergies, '
                'conditions, medicines and emergency contact. Print it or '
                'keep the PDF on your phone.',
            button: FilledButton.icon(
              key: const Key('cardPdfButton'),
              onPressed: _busy == null ? _makeCardPdf : null,
              icon: const Icon(Icons.credit_card_outlined),
              label: Text(_busy == 'card' ? 'Making the card...' : 'Make the card'),
            ),
            extra: TextButton(
              key: const Key('editProfileLink'),
              onPressed: () => _open(const ProfileScreen()),
              child: const Text('Edit my profile (blood type, contact)'),
            ),
          ),
          if (_busy != null) const LinearProgressIndicator(),
          if (_error != null)
            Card(
              color: Theme.of(context).colorScheme.errorContainer,
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Text(_error!),
              ),
            ),
          const SizedBox(height: 8),
          Text('More tools', style: textTheme.titleMedium),
          ListTile(
            key: const Key('openStockTile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.inventory_2_outlined),
            title: const Text('Medicine stock'),
            subtitle: const Text('Days left, refill and expiry'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(StockScreen(api: widget.api)),
          ),
          ListTile(
            key: const Key('openSafetyTile'),
            contentPadding: EdgeInsets.zero,
            leading: const Icon(Icons.health_and_safety_outlined),
            title: const Text('Safety check'),
            subtitle: const Text('Interactions, allergies, conditions'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () => _open(SafetyScreen(api: widget.api)),
          ),
          const SizedBox(height: 8),
          Text('Educational prototype, not medical advice.',
              style: textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({
    required this.icon,
    required this.title,
    required this.text,
    required this.button,
    this.extra,
  });

  final IconData icon;
  final String title;
  final String text;
  final Widget button;
  final Widget? extra;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, color: Theme.of(context).colorScheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(title,
                      style: Theme.of(context).textTheme.titleMedium),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(text),
            const SizedBox(height: 12),
            button,
            if (extra != null) extra!,
          ],
        ),
      ),
    );
  }
}
