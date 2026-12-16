import 'package:side_effect_tracker/models/side_effect.dart';

// ÖRNEK VERİ: Backend ve semptom çıkarma modülü hazır olmadan raporu
// gösterebilmek için elle yazıldı. Tıbbi kaynak değildir.
// 5-6. haftada yerini backend'den gelen gerçek veri alacak.

const List<MedicineSideEffects> sampleReport = [
  MedicineSideEffects(
    medicine: 'Aspirin',
    sideEffects: [
      SideEffect(name: 'Indigestion', frequency: Frequency.common),
      SideEffect(name: 'Nausea', frequency: Frequency.common),
      SideEffect(name: 'Stomach bleeding', frequency: Frequency.rare),
    ],
  ),
  MedicineSideEffects(
    medicine: 'Ibuprofen',
    sideEffects: [
      SideEffect(name: 'Heartburn', frequency: Frequency.common),
      SideEffect(name: 'Dizziness', frequency: Frequency.common),
      SideEffect(name: 'Stomach ulcer', frequency: Frequency.rare),
    ],
  ),
  MedicineSideEffects(
    medicine: 'Amoxicillin',
    sideEffects: [
      SideEffect(name: 'Diarrhoea', frequency: Frequency.common),
      SideEffect(name: 'Nausea', frequency: Frequency.common),
      SideEffect(name: 'Itchy rash', frequency: Frequency.rare),
    ],
  ),
];

/// Sunumda seçilebilen 3 red-flag senaryosu.
const List<RedFlagScenario> sampleRedFlagScenarios = [
  RedFlagScenario(
    symptom: 'Chest pain',
    medicine: 'Ibuprofen',
    frequency: Frequency.rare,
  ),
  RedFlagScenario(
    symptom: 'Difficulty breathing',
    medicine: 'Aspirin',
    frequency: Frequency.rare,
  ),
  RedFlagScenario(
    symptom: 'Severe allergic reaction',
    medicine: 'Amoxicillin',
    frequency: Frequency.rare,
  ),
];
