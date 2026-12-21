import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/screens/daily_diary_screen.dart';
import 'package:side_effect_tracker/screens/insights_screen.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';
import 'package:side_effect_tracker/screens/side_effect_report_screen.dart';

/// Main frame with the bottom menu: switches between the 4 screens.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.api});

  /// Tests pass a fake backend; if empty, the real ApiClient is used.
  final ApiClient? api;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  // One ApiClient, shared by the screens.
  late final ApiClient _api = widget.api ?? ApiClient();

  /// Increases each time the Insights tab is opened, so the screen reads its data again.
  final ValueNotifier<int> _insightsOpened = ValueNotifier(0);
  static const int _insightsIndex = 3;

  // IndexedStack keeps all screens alive: added medicines and
  // typed text are not lost when the tab changes.
  late final List<Widget> _screens = [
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
    setState(() => _selectedIndex = index);
    if (index == _insightsIndex) _insightsOpened.value++;
  }

  @override
  void dispose() {
    openTabRequest.removeListener(_onTabRequest);
    _insightsOpened.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
          if (index == _insightsIndex) _insightsOpened.value++;
        },
        destinations: const [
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
