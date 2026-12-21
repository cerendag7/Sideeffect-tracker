import 'package:flutter/material.dart';
import 'package:side_effect_tracker/app.dart';

void main() {
  // İlk açılışta karşılama ve uyarı ekranı gösterilir.
  runApp(const SideEffectTrackerApp(requireOnboarding: true));
}
