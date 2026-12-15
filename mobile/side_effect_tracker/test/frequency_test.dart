import 'package:flutter_test/flutter_test.dart';
import 'package:side_effect_tracker/logic/frequency_mapper.dart';
import 'package:side_effect_tracker/models/side_effect.dart';

void main() {
  group('frequencyFromBackend', () {
    test('words on the label', () {
      expect(frequencyFromBackend(text: 'common', lower: 0.01, upper: 1.0),
          Frequency.common);
      expect(frequencyFromBackend(text: 'very common'), Frequency.common);
      expect(frequencyFromBackend(text: 'frequent'), Frequency.common);
      expect(frequencyFromBackend(text: 'rare', lower: 0.0001, upper: 0.001),
          Frequency.rare);
      expect(frequencyFromBackend(text: 'very rare'), Frequency.rare);
      expect(frequencyFromBackend(text: 'uncommon'), Frequency.rare);
      expect(frequencyFromBackend(text: 'infrequent'), Frequency.rare);
    });

    test('words are not case sensitive', () {
      expect(frequencyFromBackend(text: ' Common '), Frequency.common);
    });

    test('percentages: 1% and above is common, below is rare', () {
      expect(frequencyFromBackend(text: '21%', lower: 0.21, upper: 0.21),
          Frequency.common);
      expect(frequencyFromBackend(text: '1%', lower: 0.01, upper: 0.01),
          Frequency.common);
      expect(frequencyFromBackend(text: '0.5%', lower: 0.005, upper: 0.005),
          Frequency.rare);
    });

    test('postmarketing has no frequency', () {
      expect(frequencyFromBackend(text: 'postmarketing', lower: 0, upper: 0),
          Frequency.unknown);
    });

    test('null (OnSIDES has no frequencies) is unknown', () {
      expect(frequencyFromBackend(), Frequency.unknown);
    });

    test('numbers are used when the text is something new', () {
      expect(frequencyFromBackend(text: 'xyz', lower: 0.02), Frequency.common);
      expect(frequencyFromBackend(text: 'xyz', upper: 0.001), Frequency.rare);
    });
  });
}
