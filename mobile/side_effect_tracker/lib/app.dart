import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/logic/app_lock.dart';
import 'package:side_effect_tracker/logic/app_settings.dart';
import 'package:side_effect_tracker/logic/user_profile.dart';
import 'package:side_effect_tracker/screens/home_shell.dart';
import 'package:side_effect_tracker/screens/lock_screen.dart';
import 'package:side_effect_tracker/screens/onboarding_screen.dart';

/// Uygulamanın kök widget'ı: SideTrace başlığı, açık/koyu tema, yazı boyutu,
/// ilk açılış (karşılama + uyarı) ve ana iskelet.
class SideEffectTrackerApp extends StatefulWidget {
  const SideEffectTrackerApp({
    super.key,
    this.api,
    this.requireOnboarding = false,
  });

  /// Testte sahte backend verilir; boşsa gerçek backend'e bağlanır.
  final ApiClient? api;

  /// true: ilk açılışta karşılama ve uyarı ekranı gösterilir (main.dart bunu açar).
  final bool requireOnboarding;

  @override
  State<SideEffectTrackerApp> createState() => _SideEffectTrackerAppState();
}

class _SideEffectTrackerAppState extends State<SideEffectTrackerApp>
    with WidgetsBindingObserver {
  /// SideTrace brand colour (blue-green).
  static const Color _brand = Color(0xFF0B7A75);

  @override
  void initState() {
    super.initState();
    appSettings.load(); // Kayıtlı tema ve yazı boyutunu oku.
    if (widget.requireOnboarding) {
      appProfile.load(); // Karşılama yapıldı mı?
      appLock.load(); // Parmak izi kilidi açık mı?
      WidgetsBinding.instance.addObserver(this);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// The app goes to the background and comes back: the lock asks again after a while.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) appLock.onPaused(DateTime.now());
    if (state == AppLifecycleState.resumed) appLock.onResumed(DateTime.now());
  }

  ThemeData _theme(Brightness brightness) => ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: _brand,
          brightness: brightness,
        ),
      );

  /// Which screen opens: nothing yet (loading), the welcome screens, or the main app.
  Widget _home() {
    if (!widget.requireOnboarding) return HomeShell(api: widget.api);
    // The real app opens on Home (tests use the Medicines tab).
    if (!appProfile.loaded || !appLock.loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (!appProfile.onboardingDone) return const OnboardingScreen();
    if (appLock.isLocked) return const LockScreen();
    return HomeShell(api: widget.api, initialTab: tabHome);
  }

  @override
  Widget build(BuildContext context) {
    // Ayar değişince sadece MaterialApp yeniden çizilir; ekranların durumu korunur.
    return ListenableBuilder(
      listenable: Listenable.merge([appSettings, appProfile, appLock]),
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
        home: _home(),
      ),
    );
  }
}
