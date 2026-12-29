import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';

/// Colour and icon of a risk level. Colour never stands alone: an icon and text are always there.
/// SideTrace colours: green = low, gold = medium; red is only for emergencies.
Color riskColor(RiskLevel level, ColorScheme colors) {
  final dark = colors.brightness == Brightness.dark;
  return switch (level) {
    RiskLevel.high => Color(dark ? 0xFFE5534B : 0xFFC62F28),
    RiskLevel.medium => Color(dark ? 0xFFE0B354 : 0xFFC98412),
    RiskLevel.low => Color(dark ? 0xFF4FC3A6 : 0xFF148A72),
    RiskLevel.none => colors.outline,
  };
}

IconData riskIcon(RiskLevel level) => switch (level) {
      RiskLevel.high => Icons.error,
      RiskLevel.medium => Icons.warning_amber,
      RiskLevel.low => Icons.info_outline,
      RiskLevel.none => Icons.check_circle_outline,
    };
