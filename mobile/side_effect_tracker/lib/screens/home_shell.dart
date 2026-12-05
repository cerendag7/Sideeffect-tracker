import 'package:flutter/material.dart';
import 'package:side_effect_tracker/screens/medicine_list_screen.dart';
import 'package:side_effect_tracker/screens/placeholder_screen.dart';

/// Alt menülü ana iskelet: 3 ekran arasında geçişi yönetir.
class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _selectedIndex = 0;

  // IndexedStack ile tüm ekranlar canlı kalır:
  // sekme değişince eklenen ilaçlar veya yazılan metin kaybolmaz.
  static const List<Widget> _screens = [
    MedicineListScreen(),
    PlaceholderScreen(
      title: 'Daily Diary',
      message: 'Daily Diary screen - coming in week 3.',
    ),
    PlaceholderScreen(
      title: 'Side-Effect Report',
      message: 'Side-Effect Report screen - coming in week 4.',
    ),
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
