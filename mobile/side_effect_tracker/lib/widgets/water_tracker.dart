import 'package:flutter/material.dart';
import 'package:side_effect_tracker/data/water_storage.dart';
import 'package:side_effect_tracker/widgets/illustrations.dart';
import 'package:side_effect_tracker/widgets/picture_tile.dart';

/// Counts today's glasses of water with + and - buttons and a glass that fills up.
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
    Widget button(String key, String tooltip, IconData icon, int delta) =>
        IconButton.filledTonal(
          key: Key(key),
          tooltip: tooltip,
          visualDensity: VisualDensity.compact,
          icon: Icon(icon, size: 20),
          onPressed: _glasses + delta < 0 ? null : () => _change(delta),
        );

    return PictureTile(
      // The water rises to the new level instead of jumping.
      picture: TweenAnimationBuilder<double>(
        tween: Tween(end: (_glasses / goal).clamp(0.0, 1.0)),
        duration: const Duration(milliseconds: 300),
        builder: (context, value, _) => WaterGlass(part: value),
      ),
      title: '$_glasses / $goal glasses',
      titleKey: const Key('waterCount'),
      subtitle: 'Water',
      actions: [
        button('waterRemove', 'One glass less', Icons.remove, -1),
        button('waterAdd', 'One glass more', Icons.add, 1),
      ],
    );
  }
}
