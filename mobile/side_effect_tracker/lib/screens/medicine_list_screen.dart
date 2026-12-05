import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';

/// İlaç adı girme, listeye ekleme ve listeden silme ekranı.
/// Veri şimdilik bellekte (MedicineStore); backend bağlantısı 5. haftada.
class MedicineListScreen extends StatefulWidget {
  const MedicineListScreen({super.key});

  @override
  State<MedicineListScreen> createState() => _MedicineListScreenState();
}

class _MedicineListScreenState extends State<MedicineListScreen> {
  final MedicineStore _store = MedicineStore();
  final TextEditingController _controller = TextEditingController();
  String? _errorText;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _addMedicine() {
    final result = _store.add(_controller.text);
    setState(() {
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
  }

  void _removeMedicine(String name) {
    setState(() => _store.remove(name));
  }

  @override
  Widget build(BuildContext context) {
    final medicines = _store.medicines;

    return Scaffold(
      appBar: AppBar(title: const Text('Medicine List')),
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
                    // Kullanıcı yazmaya başlayınca eski hata mesajını kaldır.
                    onChanged: (_) {
                      if (_errorText != null) {
                        setState(() => _errorText = null);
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
                    onPressed: _addMedicine,
                    icon: const Icon(Icons.add),
                    label: const Text('Add'),
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: medicines.isEmpty
                ? const Center(child: Text('No medicines yet. Add one above.'))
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
