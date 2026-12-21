import 'package:side_effect_tracker/logic/contact_message.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/models/check_record.dart';
import 'package:side_effect_tracker/models/diary_entry.dart';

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

/// The whole body of POST /report/pdf.
Map<String, dynamic> doctorReportBody({
  required UserProfile profile,
  required List<String> medicines,
  required List<DiaryEntry> entries,
  required List<CheckRecord> records,
}) {
  return {
    'patient': {
      if (profile.name.isNotEmpty) 'name': profile.name,
      'allergies': profile.allergyList,
      'conditions': profile.conditionList,
    },
    'medicines': medicines,
    'entries': doctorEntries(entries, records),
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
