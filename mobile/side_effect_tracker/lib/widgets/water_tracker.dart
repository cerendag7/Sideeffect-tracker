import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/water_storage.dart';

/// Counts today's glasses of water with + and - buttons and a progress bar.
class WaterTracker extends StatefulWidget {
  const WaterTracker({super.key});

  @override
  State<WaterTracker> createState() => _WaterTrackerState();
}

class _WaterTrackerState extends State<WaterTracker> {
  final WaterStorage _storage = WaterStorage();
  int _glasses = 0;

  @override
  void initState() {
    super.initState();
    WaterStorage.changes.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    WaterStorage.changes.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    final glasses = await _storage.today();
    if (mounted) setState(() => _glasses = glasses);
  }

  Future<void> _change(int delta) async {
    final value = await _storage.setToday(_glasses + delta);
    if (mounted) setState(() => _glasses = value);
  }

  @override
  Widget build(BuildContext context) {
    const goal = WaterStorage.goal;
    return Row(
      children: [
        IconButton.filledTonal(
          key: const Key('waterRemove'),
          tooltip: 'One glass less',
          icon: const Icon(Icons.remove),
          onPressed: _glasses == 0 ? null : () => _change(-1),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '$_glasses / $goal glasses',
                key: const Key('waterCount'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              const SizedBox(height: 6),
              // The bar slides to the new value instead of jumping.
              TweenAnimationBuilder<double>(
                tween: Tween(end: (_glasses / goal).clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 300),
                builder: (context, value, _) => LinearProgressIndicator(
                  value: value,
                  minHeight: 8,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        IconButton.filled(
          key: const Key('waterAdd'),
          tooltip: 'One glass more',
          icon: const Icon(Icons.add),
          onPressed: () => _change(1),
        ),
      ],
    );
  }
}
