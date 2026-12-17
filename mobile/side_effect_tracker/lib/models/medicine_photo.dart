/// One active ingredient read from a photo of the box (POST /medicine-from-photo).
class PhotoMedicine {
  const PhotoMedicine({
    required this.brand,
    required this.ingredient,
    required this.strength,
    required this.drug,
    required this.suggestions,
  });

  factory PhotoMedicine.fromJson(Map<String, dynamic> json) => PhotoMedicine(
        brand: json['brand'] as String? ?? '',
        ingredient: json['ingredient'] as String? ?? '',
        strength: json['strength'] as String? ?? '',
        drug: json['drug'] as String?,
        suggestions: List<String>.from(
            (json['suggestions'] as List<dynamic>?) ?? const []),
      );

  final String brand;
  final String ingredient;
  final String strength;

  /// Name in the database; null if this medicine is not in the database.
  final String? drug;

  /// Similar names. They can be other medicines, so the user decides.
  final List<String> suggestions;

  /// "Parol, paracetamol, 500 mg"
  String get readText =>
      [brand, ingredient, strength].where((part) => part.isNotEmpty).join(', ');
}

/// Answer with the weekly summary (POST /weekly-summary).
class WeekSummary {
  const WeekSummary({required this.text, required this.usedAi});

  final String text;
  final bool usedAi;
}
