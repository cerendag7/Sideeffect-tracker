/// Yan etki sıklığı. Etiket ekranda aynen gösterilir.
/// Unknown: ilaç etiketinde sıklık bilgisi yok (backend `null` gönderir).
enum Frequency {
  common('Common'),
  rare('Rare'),
  unknown('Unknown');

  const Frequency(this.label);
  final String label;
}

/// Tek bir yan etki: adı ve sıklığı.
class SideEffect {
  const SideEffect({required this.name, required this.frequency});

  final String name;
  final Frequency frequency;
}

/// Bir ilaç ve rapordaki yan etkileri.
class MedicineSideEffects {
  const MedicineSideEffects({required this.medicine, required this.sideEffects});

  final String medicine;
  final List<SideEffect> sideEffects;
}

/// Sunumda seçilebilen tehlike işareti (red-flag) senaryosu.
class RedFlagScenario {
  const RedFlagScenario({
    required this.symptom,
    required this.medicine,
    required this.frequency,
  });

  final String symptom;
  final String medicine;
  final Frequency frequency;
}
