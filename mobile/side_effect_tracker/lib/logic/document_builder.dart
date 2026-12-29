import 'package:side_effect_tracker/logic/contact_message.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';
import 'package:side_effect_tracker/models/medicine.dart';

/// Builds the request bodies for the doctor's PDF and the emergency card.
/// Pure functions (no phone or network), so they are easy to test.

/// The newest [max] diary notes with the symptoms the app found in each (POST /report/pdf `entries`).
List<Map<String, dynamic>> doctorEntries(
  List<DiaryEntry> entries,
  List<CheckRecord> records, {
  int max = 30,
}) {
  final newestFirst = [...entries]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
  return [
    for (final entry in newestFirst.take(max))
      {
        'date': entry.createdAt.toIso8601String().substring(0, 10),
        'note': entry.text,
        'symptoms': [
          for (final record in records)
            if (record.noteCreatedAt == entry.createdAt)
              for (final s in record.symptoms) s.name,
        ],
      },
  ];
}

/// What the user chose on "What goes into the report?" (POST /report/pdf `include`).
/// A part set to false is left out of the PDF; all parts are in by default.
class ReportParts {
  const ReportParts({
    this.patient = true,
    this.medicines = true,
    this.sideEffects = true,
    this.safety = true,
    this.diary = true,
    this.diaryNotes = true,
  });

  final bool patient;
  final bool medicines;
  final bool sideEffects;
  final bool safety;

  /// The diary's dates and symptoms.
  final bool diary;

  /// The text of each note (only matters when [diary] is on).
  final bool diaryNotes;

  ReportParts copyWith({
    bool? patient,
    bool? medicines,
    bool? sideEffects,
    bool? safety,
    bool? diary,
    bool? diaryNotes,
  }) =>
      ReportParts(
        patient: patient ?? this.patient,
        medicines: medicines ?? this.medicines,
        sideEffects: sideEffects ?? this.sideEffects,
        safety: safety ?? this.safety,
        diary: diary ?? this.diary,
        diaryNotes: diaryNotes ?? this.diaryNotes,
      );

  Map<String, bool> toApi() => {
        'patient': patient,
        'medicines': medicines,
        'side_effects': sideEffects,
        'safety': safety,
        'diary': diary,
        'diary_notes': diaryNotes,
      };
}

/// The whole body of POST /report/pdf.
/// [medicines] are names (String) or [Medicine] objects with type and dates.
Map<String, dynamic> doctorReportBody({
  required UserProfile profile,
  required List<Object> medicines,
  required List<DiaryEntry> entries,
  required List<CheckRecord> records,
  ReportParts parts = const ReportParts(),
}) {
  return {
    'patient': {
      if (profile.name.isNotEmpty) 'name': profile.name,
      if (profile.bloodType.isNotEmpty) 'blood_type': profile.bloodType,
      'pregnant': profile.pregnant,
      'breastfeeding': profile.breastfeeding,
      'allergies': profile.allergyList,
      'conditions': profile.conditionList,
    },
    'medicines': [for (final m in medicines) medicineForApi(m)],
    'entries': doctorEntries(entries, records),
    'include': parts.toApi(),
  };
}

/// The whole body of POST /emergency-card/pdf. The server needs a name, so a missing one is filled in.
Map<String, dynamic> emergencyCardBody({
  required UserProfile profile,
  required List<String> medicines,
}) {
  return {
    'name': profile.name.isEmpty ? 'Name not given' : profile.name,
    if (profile.bloodType.isNotEmpty) 'blood_type': profile.bloodType,
    // Paramedics need to know this too (the backend prints it on the card).
    'pregnant': profile.pregnant,
    'breastfeeding': profile.breastfeeding,
    'allergies': profile.allergyList,
    'conditions': profile.conditionList,
    'medicines': medicines,
    'emergency_contacts': [
      if (isValidPhone(profile.contactPhone))
        {
          'name': profile.contactName.isEmpty
              ? 'Emergency contact'
              : profile.contactName,
          'phone': profile.contactPhone,
        },
    ],
  };
}
