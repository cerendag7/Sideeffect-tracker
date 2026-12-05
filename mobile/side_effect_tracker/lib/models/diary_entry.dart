/// Basit günlük kaydı modeli: not metni + oluşturulma zamanı.
class DiaryEntry {
  const DiaryEntry({required this.text, required this.createdAt});

  final String text;
  final DateTime createdAt;

  /// Cihaza kaydetmek için Map'e (sonra JSON'a) çevir.
  Map<String, dynamic> toJson() {
    return {
      'text': text,
      // ISO 8601: "2026-12-05T17:04:00.000" -> geri okurken tarih kaybolmaz.
      'createdAt': createdAt.toIso8601String(),
    };
  }

  /// Cihazdan okunan Map'ten nesneyi yeniden oluştur.
  factory DiaryEntry.fromJson(Map<String, dynamic> json) {
    return DiaryEntry(
      text: json['text'] as String,
      createdAt: DateTime.parse(json['createdAt'] as String),
    );
  }
}
