/// Backend adresi. Varsayılan: Android emülatörün bilgisayara açılan adresi.
///
/// Gerçek telefonda veya APK'da bilgisayarın IP adresi verilir:
///   flutter run --dart-define=API_BASE_URL=http://192.168.1.20:8000
class ApiConfig {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );
}
