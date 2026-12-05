import 'package:flutter/material.dart';
import 'package:side_effect_tracker/screens/home_shell.dart';

/// Uygulamanın kök widget'ı: başlık, tema ve ana iskelet (HomeShell).
class SideEffectTrackerApp extends StatelessWidget {
  const SideEffectTrackerApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'SideEffect Tracker',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.teal),
      ),
      home: const HomeShell(),
    );
  }
}
