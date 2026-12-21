import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/data/stock_storage.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/models/stock_models.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';
import 'package:side_effect_tracker/widgets/empty_state.dart';

/// Medicine stock: pills left, pills per day and the expiry date of each box.
/// The numbers stay on the phone; the backend (POST /stock) only calculates
/// how many days are left and warns about refills and expiry.
class StockScreen extends StatefulWidget {
  const StockScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<StockScreen> createState() => _StockScreenState();
}

class _StockScreenState extends State<StockScreen> {
  final StockStorage _storage = StockStorage();
  List<String> _medicines = const [];
  bool _loaded = false;
  bool _loading = false;
  String? _error;

  // One set of fields per medicine (same order as _medicines).
  final List<TextEditingController> _pills = [];
  final List<TextEditingController> _daily = [];
  final List<DateTime?> _expiry = [];
  Map<String, StockResult> _results = {};

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    for (final c in [..._pills, ..._daily]) {
      c.dispose();
    }
    super.dispose();
  }

  String _format(double? value) {
    if (value == null) return '';
    return value == value.roundToDouble() ? '${value.toInt()}' : '$value';
  }

  Future<void> _load() async {
    final medicines = await MedicineStorage().loadMedicines();
    final saved = await _storage.load();
    if (!mounted) return;
    setState(() {
      _medicines = medicines;
      for (final name in medicines) {
        final entry = saved[StockStorage.keyOf(name)];
        _pills.add(TextEditingController(text: _format(entry?.pillsLeft)));
        _daily.add(TextEditingController(text: _format(entry?.dailyDose)));
        _expiry.add(entry?.expiry);
      }
      _loaded = true;
    });
  }

  double? _number(TextEditingController controller) =>
      double.tryParse(controller.text.trim().replaceAll(',', '.'));

  Future<void> _pickExpiry(int index) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiry[index] ?? now.add(const Duration(days: 365)),
      firstDate: DateTime(now.year - 1),
      lastDate: DateTime(now.year + 15),
    );
    if (picked != null) setState(() => _expiry[index] = picked);
  }

  Future<void> _check() async {
    final items = <StockItemInput>[];
    for (var i = 0; i < _medicines.length; i++) {
      final entry = StockEntry(
        pillsLeft: _number(_pills[i]),
        dailyDose: _number(_daily[i]),
        expiry: _expiry[i],
      );
      await _storage.save(_medicines[i], entry); // Keep what was typed.
      if (entry.pillsLeft != null ||
          entry.dailyDose != null ||
          entry.expiry != null) {
        items.add(StockItemInput(
          medicine: _medicines[i],
          pillsLeft: entry.pillsLeft,
          dailyDose: entry.dailyDose,
          expiry: entry.expiry,
        ));
      }
    }
    if (items.isEmpty) {
      setState(() => _error = 'Type the pills left or the expiry date of at least one medicine.');
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await widget.api.stock(items);
      if (!mounted) return;
      setState(() {
        _loading = false;
        _results = {
          for (final r in results) StockStorage.keyOf(r.medicine): r,
        };
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = e.message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicine stock'),
        actions: const [EmergencyButton()],
      ),
      body: !_loaded
          ? const Center(child: CircularProgressIndicator())
          : _medicines.isEmpty
              ? const EmptyState(
                  icon: Icons.inventory_2_outlined,
                  title: 'No medicines yet',
                  message: 'Add your medicines in the Medicines tab first.',
                )
              : ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const Text(
                      'Type how many pills are left and how many you take '
                      'each day. The app tells you when to buy more.',
                    ),
                    const SizedBox(height: 12),
                    for (var i = 0; i < _medicines.length; i++) _card(context, i),
                    if (_error != null)
                      Card(
                        color: Theme.of(context).colorScheme.errorContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Text(_error!),
                        ),
                      ),
                    const SizedBox(height: 8),
                    FilledButton.icon(
                      key: const Key('checkStockButton'),
                      onPressed: _loading ? null : _check,
                      icon: const Icon(Icons.calculate_outlined),
                      label: const Text('Check my stock'),
                    ),
                    if (_loading)
                      const Padding(
                        padding: EdgeInsets.only(top: 12),
                        child: LinearProgressIndicator(),
                      ),
                  ],
                ),
    );
  }

  Widget _card(BuildContext context, int i) {
    final colors = Theme.of(context).colorScheme;
    final result = _results[StockStorage.keyOf(_medicines[i])];
    final date = _expiry[i];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(_medicines[i], style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    key: Key('stockPills$i'),
                    controller: _pills[i],
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Pills left',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextField(
                    key: Key('stockDaily$i'),
                    controller: _daily[i],
                    keyboardType:
                        const TextInputType.numberWithOptions(decimal: true),
                    decoration: const InputDecoration(
                      labelText: 'Pills per day',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                OutlinedButton.icon(
                  key: Key('stockExpiry$i'),
                  onPressed: () => _pickExpiry(i),
                  icon: const Icon(Icons.event_outlined),
                  label: Text(date == null
                      ? 'Expiry date'
                      : 'Expires ${date.toIso8601String().substring(0, 10)}'),
                ),
                if (date != null)
                  IconButton(
                    tooltip: 'Remove the date',
                    icon: const Icon(Icons.close),
                    onPressed: () => setState(() => _expiry[i] = null),
                  ),
              ],
            ),
            if (result != null) ...[
              const Divider(height: 24),
              if (result.daysLeft != null)
                Row(
                  children: [
                    Icon(
                      result.refillSoon
                          ? Icons.shopping_cart_outlined
                          : Icons.check_circle_outline,
                      color: result.refillSoon ? colors.error : colors.primary,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${result.daysLeft!.floor()} days left'
                        '${result.runsOutOn == null ? '' : ' (until ${result.runsOutOn})'}',
                        style: Theme.of(context).textTheme.titleSmall,
                      ),
                    ),
                  ],
                ),
              for (final warning in result.warnings)
                Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    warning,
                    style: TextStyle(
                      color: result.needsAttention ? colors.error : null,
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }
}
