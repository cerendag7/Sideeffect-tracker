import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/screens/daily_diary_screen.dart';
import 'package:side_effect_tracker/screens/home_screen.dart';
import 'package:side_effect_tracker/screens/insights_screen.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';
import 'package:side_effect_tracker/screens/side_effect_report_screen.dart';

/// Main frame with the bottom menu: switches between the 5 screens.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.api, this.initialTab = tabMedicines});

  /// Tests pass a fake backend; if empty, the real ApiClient is used.
  final ApiClient? api;

  /// Which tab opens first (the app opens on Home, see app.dart).
  final int initialTab;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  late int _selectedIndex = widget.initialTab;

  // One ApiClient, shared by the screens.
  late final ApiClient _api = widget.api ?? ApiClient();

  /// Increase each time the tab is opened, so the screen reads its data again.
  final ValueNotifier<int> _homeOpened = ValueNotifier(0);
  final ValueNotifier<int> _insightsOpened = ValueNotifier(0);

  // IndexedStack keeps all screens alive: added medicines and
  // typed text are not lost when the tab changes.
  late final List<Widget> _screens = [
    HomeScreen(refresh: _homeOpened, api: _api),
    MedicineListScreen(api: _api),
    const DailyDiaryScreen(),
    SideEffectReportScreen(api: _api),
    InsightsScreen(api: _api, refresh: _insightsOpened),
  ];

  @override
  void initState() {
    super.initState();
    openTabRequest.addListener(_onTabRequest);
  }

  /// Another screen asked for a tab (for example "See report" after saving a note).
  void _onTabRequest() {
    final index = openTabRequest.value;
    if (index == null) return;
    openTabRequest.value = null; // Request handled.
    if (!mounted || index < 0 || index >= _screens.length) return;
    _select(index);
  }

  void _select(int index) {
    setState(() => _selectedIndex = index);
    if (index == tabHome) _homeOpened.value++;
    if (index == tabInsights) _insightsOpened.value++;
  }

  @override
  void dispose() {
    openTabRequest.removeListener(_onTabRequest);
    _homeOpened.dispose();
    _insightsOpened.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: _select,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.home_outlined),
            selectedIcon: Icon(Icons.home),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.medication_outlined),
            selectedIcon: Icon(Icons.medication),
            label: 'Medicines',
          ),
          NavigationDestination(
            icon: Icon(Icons.book_outlined),
            selectedIcon: Icon(Icons.book),
            label: 'Diary',
          ),
          NavigationDestination(
            icon: Icon(Icons.assignment_outlined),
            selectedIcon: Icon(Icons.assignment),
            label: 'Report',
          ),
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights),
            label: 'Insights',
          ),
        ],
      ),
    );
  }
}
