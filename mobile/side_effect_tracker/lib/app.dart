import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/screens/home_shell.dart';

/// Uygulamanın kök widget'ı: SideTrace başlığı, açık/koyu tema, yazı boyutu ve ana iskelet.
class SideEffectTrackerApp extends StatefulWidget {
  const SideEffectTrackerApp({super.key, this.api});

  /// Testte sahte backend verilir; boşsa gerçek backend'e bağlanır.
  final ApiClient? api;

  @override
  State<SideEffectTrackerApp> createState() => _SideEffectTrackerAppState();
}

class _SideEffectTrackerAppState extends State<SideEffectTrackerApp> {
  /// SideTrace brand colour (blue-green).
  static const Color _brand = Color(0xFF0B7A75);

  @override
  void initState() {
    super.initState();
    appSettings.load(); // Kayıtlı tema ve yazı boyutunu oku.
  }

  ThemeData _theme(Brightness brightness) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brand,
          brightness: brightness,
        ),
      );

  @override
  Widget build(BuildContext context) {
    // Ayar değişince sadece MaterialApp yeniden çizilir; ekranların durumu korunur.
    return ListenableBuilder(
      listenable: appSettings,
      builder: (context, _) => MaterialApp(
        title: 'SideTrace',
        debugShowCheckedModeBanner: false,
        theme: _theme(Brightness.light),
        darkTheme: _theme(Brightness.dark),
        themeMode: appSettings.themeMode,
        builder: (context, child) {
          // Telefonun kendi yazı boyutu ayarı ile bizim seçimimiz çarpılır.
          final system = MediaQuery.textScalerOf(context).scale(1.0);
          return MediaQuery(
            data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(system * appSettings.textScale),
            ),
            child: child ?? const SizedBox.shrink(),
          );
        },
        home: HomeShell(api: widget.api),
      ),
    );
  }
}
