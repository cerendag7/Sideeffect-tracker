import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';
import 'package:side_effect_tracker/models/api_models.dart';
import 'package:side_effect_tracker/screens/safety_screen.dart';
import 'package:side_effect_tracker/screens/stock_screen.dart';
import 'package:side_effect_tracker/screens/settings_screen.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';
import 'package:side_effect_tracker/widgets/empty_state.dart';
import 'package:side_effect_tracker/widgets/medicine_photo_button.dart';

/// Screen to enter, add and delete medicines.
/// The rules are in MedicineStore, device storage is in MedicineStorage,
/// and the name is checked by the backend (ApiClient.lookupDrug).
class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({super.key, required this.api});

  final ApiClient api;

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final MedicineStore _store = MedicineStore();
  final MedicineStorage _storage = MedicineStorage();
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  /// Names the backend suggests when it cannot find the medicine.
  List<String> _suggestions = [];

  /// true while asking the backend: the button is off, so nothing is added twice.
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _loadMedicines(); // Read the saved medicines when the screen opens.
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadMedicines() async {
    final saved = await _storage.loadMedicines();
    if (!mounted) return; // Screen closed before reading finished: do not call setState.
    setState(() {
      // Uses add(), so the same rules (empty name, duplicate) apply when loading.
      for (final name in saved) {
        _store.add(name);
      }
    });
  }

  Future<void> _addMedicine() async {
    final typed = _controller.text.trim();

    // Local rules first (instant, no internet): empty name and duplicate.
    if (typed.isEmpty) {
      setState(() {
        _errorText = 'Please enter a medicine name.';
        _suggestions = [];
      });
      return;
    }
    if (_store.contains(typed)) {
      setState(() {
        _errorText = 'This medicine is already in the list.';
        _suggestions = [];
      });
      return;
    }

    // Then the backend: does the medicine exist? Typing mistakes are corrected.
    setState(() {
      _checking = true;
      _errorText = null;
      _suggestions = [];
    });

    var name = typed;
    String notice;
    try {
      final lookup = await widget.api.lookupDrug(typed);
      // Keep the user's own spelling if it is right ("Aspirin");
      // use the backend's name if it was misspelled ("Aspirn" -> "aspirin").
      final sameName =
          MedicineStore.normalize(lookup.drug) == MedicineStore.normalize(typed);
      name = sameName ? typed : lookup.drug;
      notice = '${lookup.drug}: ${lookup.sideEffectCount} known side effects.';
    } on DrugNotFoundException catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _errorText = 'Not found in the drug database.';
        _suggestions = e.suggestions;
      });
      return;
    } on ApiException {
      // Server is off: the app still works, the medicine is added without checking.
      notice = 'Server not reachable: added without checking.';
    }

    if (!mounted) return;
    final result = _store.add(name);
    setState(() {
      _checking = false;
      switch (result) {
        case AddMedicineResult.added:
          _errorText = null;
          _controller.clear();
        case AddMedicineResult.empty:
          _errorText = 'Please enter a medicine name.';
        case AddMedicineResult.duplicate:
          _errorText = 'This medicine is already in the list.';
      }
    });
    if (result == AddMedicineResult.added) {
      _storage.saveMedicines(_store.medicines); // Save on the device.
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  /// Tapping a suggestion fills the box and adds it.
  void _useSuggestion(String name) {
    _controller.text = name;
    _addMedicine();
  }

  /// Medicines read from a photo and confirmed by the user (names come from the database).
  void _addFromPhoto(List<String> names) {
    final added = [
      for (final name in names)
        if (_store.add(name) == AddMedicineResult.added) name,
    ];
    setState(() {});
    _storage.saveMedicines(_store.medicines);
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(added.isEmpty
          ? 'Already in the list.'
          : 'Added: ${added.join(', ')}.'),
    ));
  }

  void _removeMedicine(String name) {
    setState(() => _store.remove(name));
    _storage.saveMedicines(_store.medicines); // Update the saved list too.
  }

  @override
  Widget build(BuildContext context) {
    final medicines = _store.medicines;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Medicine List'),
        actions: [
          IconButton(
            key: const Key('openStockButton'),
            tooltip: 'Medicine stock',
            icon: const Icon(Icons.inventory_2_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => StockScreen(api: widget.api),
              ),
            ),
          ),
          IconButton(
            key: const Key('openSafetyButton'),
            tooltip: 'Safety check',
            icon: const Icon(Icons.health_and_safety_outlined),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute<void>(
                builder: (_) => SafetyScreen(api: widget.api),
              ),
            ),
          ),
          const EmergencyButton(),
          const SettingsButton(),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextField(
                    key: const Key('medicineInput'),
                    controller: _controller,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _addMedicine(),
                    // Remove the old error as soon as the user types.
                    onChanged: (_) {
                      if (_errorText != null || _suggestions.isNotEmpty) {
                        setState(() {
                          _errorText = null;
                          _suggestions = [];
                        });
                      }
                    },
                    decoration: InputDecoration(
                      labelText: 'Medicine name',
                      border: const OutlineInputBorder(),
                      errorText: _errorText,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: FilledButton.icon(
                    key: const Key('addMedicineButton'),
                    onPressed: _checking ? null : _addMedicine,
                    icon: _checking
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.add),
                    label: const Text('Add'),
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(8, 0, 16, 8),
              child:
                  MedicinePhotoButton(api: widget.api, onAdd: _addFromPhoto),
            ),
          ),
          if (_suggestions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Wrap(
                  spacing: 8,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const Text('Did you mean:'),
                    for (final suggestion in _suggestions)
                      ActionChip(
                        label: Text(suggestion),
                        onPressed: () => _useSuggestion(suggestion),
                      ),
                  ],
                ),
              ),
            ),
          Expanded(
            child: medicines.isEmpty
                ? const EmptyState(
                    icon: Icons.medication_outlined,
                    title: 'No medicines yet',
                    message: 'Type a medicine name above, or take a photo '
                        'of the box. Add one to get started.',
                  )
                : ListView.builder(
                    itemCount: medicines.length,
                    itemBuilder: (context, index) {
                      final name = medicines[index];
                      return ListTile(
                        leading: const Icon(Icons.medication),
                        title: Text(name),
                        trailing: IconButton(
                          tooltip: 'Delete $name',
                          icon: const Icon(Icons.delete_outline),
                          onPressed: () => _removeMedicine(name),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
