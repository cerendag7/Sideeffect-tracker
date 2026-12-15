import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/api_client.dart';
import 'package:side_effect_tracker/screens/daily_diary_screen.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';
import 'package:side_effect_tracker/screens/side_effect_report_screen.dart';

/// Alt menülü ana iskelet: 3 ekran arasında geçişi yönetir.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.api});

  /// Testte sahte backend verilir; boşsa gerçek ApiClient kullanılır.
  final ApiClient? api;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  // Tek ApiClient, ilaç ve rapor ekranı tarafından paylaşılır.
  late final ApiClient _api = widget.api ?? ApiClient();

  // IndexedStack ile tüm ekranlar canlı kalır:
  // sekme değişince eklenen ilaçlar veya yazılan metin kaybolmaz.
  late final List<Widget> _screens = [
    MedicineListScreen(api: _api),
    const DailyDiaryScreen(),
    SideEffectReportScreen(api: _api),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _selectedIndex, children: _screens),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) {
          setState(() => _selectedIndex = index);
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
        ],
      ),
    );
  }
}
