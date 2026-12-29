import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/app_events.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';

/// Floating navy bar with the four screens used every day.
/// Everything else is in the side menu (AppMenu).
class BottomBar extends StatelessWidget {
  const BottomBar({super.key, required this.selected, required this.onSelect});

  /// Tab number from app_events.dart; Insights is not in the bar, then nothing is marked.
  final int selected;
  final ValueChanged<int> onSelect;

  static const List<(int, IconData, String)> _items = [
    (tabHome, Icons.home_outlined, 'Home'),
    (tabDiary, Icons.book_outlined, 'Diary'),
    (tabMedicines, Icons.medication_outlined, 'Medicines'),
    (tabReport, Icons.assignment_outlined, 'Report'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      minimum: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
        child: Material(
          color: AppTheme.navy,
          borderRadius: BorderRadius.circular(33),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(7),
            child: Row(
              children: [
                for (final (tab, icon, label) in _items)
                  Expanded(child: _item(tab, icon, label)),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _item(int tab, IconData icon, String label) {
    final on = selected == tab;
    final color = on ? AppTheme.navy : Colors.white;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: on ? Colors.white : Colors.transparent,
        borderRadius: BorderRadius.circular(26),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => onSelect(tab),
          child: SizedBox(
            height: 52,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 22, color: color),
                // Long words or a large text size shrink instead of overflowing.
                Flexible(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      label,
                      style: TextStyle(
                        color: color,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
