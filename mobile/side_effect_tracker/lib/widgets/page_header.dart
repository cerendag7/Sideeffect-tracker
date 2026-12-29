import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:side_effect_tracker/widgets/emergency_button.dart';
import 'package:side_effect_tracker/widgets/illustrations.dart';

/// Coloured top of a main screen: menu button, 112, title, and a white card ([child])
/// that lies half on the colour. It scrolls away with the page.
class PageHeader extends StatelessWidget {
  const PageHeader({
    super.key,
    required this.title,
    required this.child,
    this.overline,
    this.subtitle,
    this.urgent = false,
    this.actions = const [],
  });

  /// Small line above the title.
  final String? overline;
  final String title;
  final String? subtitle;
  final Widget child;

  /// true: red version for an emergency result.
  final bool urgent;
  final List<Widget> actions;

  /// The menu belongs to the main frame (HomeShell), not to the single screen.
  static void _openMenu(BuildContext context) {
    final frame = context.findRootAncestorStateOfType<ScaffoldState>();
    if (frame != null && frame.hasDrawer) frame.openDrawer();
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    const white = Colors.white;
    final soft = white.withValues(alpha: 0.88);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Stack(
        children: [
          // The last part stays free, so the card lies half on the colour.
          Positioned(
            left: 0,
            right: 0,
            top: 0,
            bottom: 72,
            child: ExcludeSemantics(
              child: RepaintBoundary(
                child: CustomPaint(painter: HeaderPainter(urgent: urgent)),
              ),
            ),
          ),
          SafeArea(
            bottom: false,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 4, 12, 0),
                  child: IconTheme.merge(
                    data: const IconThemeData(color: white),
                    child: Row(
                      children: [
                        IconButton(
                          key: const Key('openMenuButton'),
                          tooltip: 'Menu',
                          color: white,
                          icon: const Icon(Icons.menu),
                          onPressed: () => _openMenu(context),
                        ),
                        const Spacer(),
                        ...actions,
                        const EmergencyButton(),
                      ],
                    ),
                  ),
                ),
                Padding(
                  // Room on the right for the drawing.
                  padding: const EdgeInsets.fromLTRB(20, 12, 140, 18),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (overline != null)
                        Text(overline!,
                            style: text.bodyMedium?.copyWith(color: soft)),
                      Text(
                        title,
                        style: text.headlineMedium?.copyWith(color: white),
                      ),
                      if (subtitle != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(subtitle!,
                              style: text.bodyMedium?.copyWith(color: soft)),
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: Card(
                    margin: EdgeInsets.zero,
                    elevation: AppTheme.cardElevation,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: child,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
