/// Helpers for "Tell my contact": the SMS text and the sms: link.
/// No permission is needed: the phone's message app opens and the user presses send.

/// Keeps digits and a leading "+" ("0532 000 00 00" -> "05320000000").
String cleanPhone(String raw) {
  final trimmed = raw.trim();
  final digits = trimmed.replaceAll(RegExp(r'[^0-9]'), '');
  return trimmed.startsWith('+') ? '+$digits' : digits;
}

/// A phone number is accepted when it has 7-15 digits.
bool isValidPhone(String raw) {
  final digits = cleanPhone(raw).replaceAll('+', '');
  return digits.length >= 7 && digits.length <= 15;
}

/// The message that is put in the SMS. [symptoms] are the serious symptoms found (may be empty).
String emergencyText({required String userName, List<String> symptoms = const []}) {
  final who = userName.trim().isEmpty ? 'I' : "I'm $userName and I";
  final what = symptoms.isEmpty
      ? 'may have a serious reaction to my medicine'
      : 'may have a serious reaction to my medicine (${symptoms.join(', ')})';
  return 'SideTrace: $who $what. Please call me or come to me. '
      'If you cannot reach me, call 112.';
}

/// sms: link with the text already written. Spaces must be %20 (not "+") for message apps.
Uri smsUri(String phone, String text) =>
    Uri.parse('sms:${cleanPhone(phone)}?body=${Uri.encodeComponent(text)}');
