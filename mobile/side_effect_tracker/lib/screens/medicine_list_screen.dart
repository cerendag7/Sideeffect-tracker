import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/data/medicine_storage.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';
import 'package:side_effect_tracker/models/api_models.dart';

/// İlaç adı girme, listeye ekleme ve listeden silme ekranı.
/// Kurallar MedicineStore'da, cihazda saklama MedicineStorage'da,
/// ilaç adı doğrulama backend'de (ApiClient.lookupDrug).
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

  /// Backend ilacı bulamadığında önerdiği adlar.
  List<String> _suggestions = [];

  /// Backend'e sorulurken true: düğme kapanır, aynı ilaç iki kez eklenmez.
  bool _checking = false;

  @override
  void initState() {
    super.initState();
    _loadMedicines(); // Ekran ilk açıldığında kayıtlı ilaçları cihazdan oku.
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _loadMedicines() async {
    final saved = await _storage.loadMedicines();
    if (!mounted) return; // Okuma bitmeden ekran kapandıysa setState yapma.
    setState(() {
      // add() kullanıyoruz: aynı kurallar (boş ad, tekrar) yüklerken de geçerli.
      for (final name in saved) {
        _store.add(name);
      }
    });
  }

  Future<void> _addMedicine() async {
    final typed = _controller.text.trim();

    // Önce yerel kurallar (anında, internet gerekmez): boş ad ve tekrar.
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

    // Sonra backend: ilaç gerçekten var mı? Yazım hatası düzeltilir.
    setState(() {
      _checking = true;
      _errorText = null;
      _suggestions = [];
    });

    var name = typed;
    String notice;
    try {
      final lookup = await widget.api.lookupDrug(typed);
      // Kullanıcı doğru yazdıysa kendi yazımını koru ("Aspirin");
      // yazım hatası varsa backend'in adını kullan ("Aspirn" -> "aspirin").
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
      // Sunucu kapalı: uygulama yine de çalışsın, ilaç doğrulanmadan eklenir.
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
      _storage.saveMedicines(_store.medicines); // Cihaza kaydet.
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(notice)));
    }
  }

  /// Önerilen ada dokununca kutuya yaz ve ekle.
  void _useSuggestion(String name) {
    _controller.text = name;
    _addMedicine();
  }

  void _removeMedicine(String name) {
    setState(() => _store.remove(name));
    _storage.saveMedicines(_store.medicines); // Cihazdaki kaydı da güncelle.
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
