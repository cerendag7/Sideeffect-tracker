import 'package:flutter_test/flutter_test.dart';
import 'package:side_effect_tracker/logic/medicine_store.dart';

void main() {
  group('MedicineStore', () {
    test('adds a trimmed medicine name', () {
      final store = MedicineStore();
      expect(store.add('  Aspirin '), AddMedicineResult.added);
      expect(store.medicines, ['Aspirin']);
    });

    test('rejects empty or blank names', () {
      final store = MedicineStore();
      expect(store.add(''), AddMedicineResult.empty);
      expect(store.add('   '), AddMedicineResult.empty);
      expect(store.medicines, isEmpty);
    });

    test('rejects the same medicine in a different case', () {
      final store = MedicineStore();
      store.add('Aspirin');
      expect(store.add('aspirin'), AddMedicineResult.duplicate);
      expect(store.add(' ASPIRIN '), AddMedicineResult.duplicate);
      expect(store.medicines.length, 1);
    });

    test('removes a medicine', () {
      final store = MedicineStore();
      store.add('Aspirin');
      store.add('Ibuprofen');
      store.remove('Aspirin');
      expect(store.medicines, ['Ibuprofen']);
    });
  });
}
