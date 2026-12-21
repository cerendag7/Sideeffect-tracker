/// What the user typed for one medicine box (sent to POST /stock).
class StockItemInput {
  const StockItemInput({
    required this.medicine,
    this.pillsLeft,
    this.dailyDose,
    this.expiry,
  });

  final String medicine;
  final double? pillsLeft;
  final double? dailyDose;
  final DateTime? expiry;

  Map<String, dynamic> toJson() => {
        'medicine': medicine,
        if (pillsLeft != null) 'pills_left': pillsLeft,
        if (dailyDose != null) 'daily_dose': dailyDose,
        if (expiry != null) 'expiry': expiry!.toIso8601String().substring(0, 10),
      };
}

/// The calculated answer for one box (the POST /stock answer is a list of these).
class StockResult {
  const StockResult({
    required this.medicine,
    this.daysLeft,
    this.runsOutOn,
    this.refillSoon = false,
    this.expiry,
    this.expired = false,
    this.expiresSoon = false,
    this.expiresBeforeFinished = false,
    this.warnings = const [],
  });

  factory StockResult.fromJson(Map<String, dynamic> json) {
    return StockResult(
      medicine: json['medicine'] as String? ?? '',
      daysLeft: (json['days_left'] as num?)?.toDouble(),
      runsOutOn: json['runs_out_on'] as String?,
      refillSoon: json['refill_soon'] as bool? ?? false,
      expiry: json['expiry'] as String?,
      expired: json['expired'] as bool? ?? false,
      expiresSoon: json['expires_soon'] as bool? ?? false,
      expiresBeforeFinished: json['expires_before_finished'] as bool? ?? false,
      warnings: [
        for (final w in (json['warnings'] as List<dynamic>?) ?? const []) '$w',
      ],
    );
  }

  final String medicine;
  final double? daysLeft;
  final String? runsOutOn;
  final bool refillSoon;
  final String? expiry;
  final bool expired;
  final bool expiresSoon;
  final bool expiresBeforeFinished;
  final List<String> warnings;

  /// Something the user should act on (buy more, or do not use).
  bool get needsAttention =>
      refillSoon || expired || expiresSoon || expiresBeforeFinished;
}
