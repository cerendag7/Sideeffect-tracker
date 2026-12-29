import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/risk_level.dart';
import 'package:side_effect_tracker/theme/app_theme.dart';
import 'package:side_effect_tracker/utils/risk_style.dart';

/// All drawings of the app are made with code: no image files, sharp on every screen.

/// Draws a capsule around (0, 0), 180 wide and 76 high.
void _drawCapsule(Canvas canvas, Color left, Color right) {
  const box = Rect.fromLTRB(-90, -38, 90, 38);
  final shape = RRect.fromRectAndRadius(box, const Radius.circular(38));
  Paint half(Color color) => Paint()
    ..shader = LinearGradient(
      begin: Alignment.topCenter,
      end: Alignment.bottomCenter,
      colors: [color, Color.lerp(color, const Color(0xFF3A1A4A), 0.28)!],
    ).createShader(box);

  canvas.save();
  canvas.clipRRect(shape);
  canvas.drawRect(const Rect.fromLTRB(-90, -38, 0, 38), half(left));
  canvas.drawRect(const Rect.fromLTRB(0, -38, 90, 38), half(right));
  canvas.drawRect(
    const Rect.fromLTRB(-3, -38, 3, 38),
    Paint()..color = const Color(0x1A000000),
  );
  canvas.restore();
  canvas.drawLine(
    const Offset(-52, -25),
    const Offset(54, -25),
    Paint()
      ..color = const Color(0x99FFFFFF)
      ..strokeWidth = 7
      ..strokeCap = StrokeCap.round,
  );
}

void _drawTablet(Canvas canvas, Offset center, double r, Color top, Color side) {
  canvas.drawCircle(center + Offset(0, r * 0.22), r, Paint()..color = side);
  canvas.drawCircle(center, r, Paint()..color = top);
  canvas.drawLine(
    center + Offset(-r * 0.5, -r * 0.2),
    center + Offset(r * 0.5, r * 0.2),
    Paint()
      ..color = side
      ..strokeWidth = r * 0.18
      ..strokeCap = StrokeCap.round,
  );
}

/// Background of the page header: navy with a coral glow and medicines on the right.
/// [urgent] is the red version with a warning sign.
class HeaderPainter extends CustomPainter {
  const HeaderPainter({this.urgent = false});

  final bool urgent;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.clipRect(area);
    canvas.drawRect(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: urgent
              ? const [Color(0xFF8F1512), Color(0xFFC2261D)]
              : const [AppTheme.navy, AppTheme.blue],
        ).createShader(area),
    );

    void glow(Offset center, double radius, Color color) => canvas.drawCircle(
          center,
          radius,
          Paint()
            ..shader = RadialGradient(
              colors: [color, color.withValues(alpha: 0)],
            ).createShader(Rect.fromCircle(center: center, radius: radius)),
        );
    if (!urgent) {
      glow(Offset(size.width - 150, size.height + 10), 150,
          const Color(0x997B6CF0));
      glow(Offset(size.width - 10, size.height - 60), 150,
          AppTheme.coral.withValues(alpha: 0.75));
    }

    final middle = Offset(size.width - 78, 128);
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x21FFFFFF);
    for (final radius in [70.0, 104.0, 140.0]) {
      canvas.drawCircle(middle, radius, ring);
    }

    if (urgent) {
      _drawWarning(canvas, middle);
      return;
    }
    canvas.save();
    canvas.translate(middle.dx, middle.dy);
    canvas.rotate(-0.6);
    canvas.scale(0.72);
    _drawCapsule(canvas, AppTheme.coral, const Color(0xFFFFF1EC));
    canvas.restore();
    _drawTablet(canvas, middle + const Offset(-50, -38), 13, Colors.white,
        const Color(0xFFC9CDE6));
    _drawTablet(canvas, middle + const Offset(50, 62), 10,
        const Color(0xFFFFD36B), const Color(0xFFD89A24));
  }

  void _drawWarning(Canvas canvas, Offset c) {
    final sign = Path()
      ..moveTo(c.dx, c.dy - 38)
      ..lineTo(c.dx + 40, c.dy + 30)
      ..lineTo(c.dx - 40, c.dy + 30)
      ..close();
    final white = Paint()
      ..color = Colors.white
      ..strokeWidth = 14
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(sign, white);
    canvas.drawPath(sign, white..style = PaintingStyle.stroke);
    const red = Color(0xFFB31F1A);
    canvas.drawLine(
      c + const Offset(0, -14),
      c + const Offset(0, 9),
      Paint()
        ..color = red
        ..strokeWidth = 9
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(c + const Offset(0, 25), 5.5, Paint()..color = red);
  }

  @override
  bool shouldRepaint(HeaderPainter oldDelegate) => oldDelegate.urgent != urgent;
}

/// A small capsule, for the medicine list. [index] changes the colour.
class CapsuleArt extends StatelessWidget {
  const CapsuleArt({super.key, this.index = 0, this.width = 84});

  final int index;
  final double width;

  static const List<(Color, Color)> _colors = [
    (AppTheme.coral, Color(0xFFFFF1EC)),
    (Color(0xFF3A56C5), Color(0xFFDCE4FF)),
    (Color(0xFF23A488), Color(0xFFDDF5EE)),
    (Color(0xFFF2B33D), Color(0xFFFFF3D6)),
  ];

  @override
  Widget build(BuildContext context) {
    final (left, right) = _colors[index % _colors.length];
    return CustomPaint(
      size: Size(width, width * 76 / 180),
      painter: _CapsulePainter(left, right),
    );
  }
}

class _CapsulePainter extends CustomPainter {
  const _CapsulePainter(this.left, this.right);

  final Color left;
  final Color right;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.translate(size.width / 2, size.height / 2);
    canvas.scale(size.width / 180);
    _drawCapsule(canvas, left, right);
  }

  @override
  bool shouldRepaint(_CapsulePainter oldDelegate) =>
      oldDelegate.left != left || oldDelegate.right != right;
}

/// Half-round gauge of the last risk level; empty if nothing was checked yet.
class RiskGauge extends StatelessWidget {
  const RiskGauge({super.key, this.level});

  final RiskLevel? level;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return CustomPaint(
      size: const Size(84, 52),
      painter: _GaugePainter(
        part: (level?.index ?? 0) / 3,
        color: riskColor(level ?? RiskLevel.none, colors),
        track: colors.surfaceContainerHighest,
        needle: colors.onSurface,
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  const _GaugePainter({
    required this.part,
    required this.color,
    required this.track,
    required this.needle,
  });

  /// 0 = none, 1/3 = low, 2/3 = medium, 1 = high.
  final double part;
  final Color color;
  final Color track;
  final Color needle;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height - 6);
    final radius = size.width / 2 - 7;
    final arc = Rect.fromCircle(center: center, radius: radius);
    final line = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 10
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(arc, math.pi, math.pi, false, line..color = track);
    if (part > 0) {
      canvas.drawArc(arc, math.pi, math.pi * part, false, line..color = color);
    }
    final angle = math.pi + math.pi * part;
    canvas.drawLine(
      center,
      center + Offset(math.cos(angle), math.sin(angle)) * (radius - 9),
      Paint()
        ..color = needle
        ..strokeWidth = 3.5
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(center, 5, Paint()..color = needle);
  }

  @override
  bool shouldRepaint(_GaugePainter oldDelegate) =>
      oldDelegate.part != part ||
      oldDelegate.color != color ||
      oldDelegate.track != track ||
      oldDelegate.needle != needle;
}

/// A glass that fills up: [part] is 0 (empty) to 1 (full).
class WaterGlass extends StatelessWidget {
  const WaterGlass({super.key, required this.part});

  final double part;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      size: const Size(40, 52),
      painter: _GlassPainter(
        part: part,
        edge: Theme.of(context).colorScheme.outline,
      ),
    );
  }
}

class _GlassPainter extends CustomPainter {
  const _GlassPainter({required this.part, required this.edge});

  final double part;
  final Color edge;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final glass = Path()
      ..moveTo(1.5, 1.5)
      ..lineTo(w - 1.5, 1.5)
      ..lineTo(w - 6, h - 5)
      ..quadraticBezierTo(w - 6.5, h - 1.5, w - 10, h - 1.5)
      ..lineTo(10, h - 1.5)
      ..quadraticBezierTo(6.5, h - 1.5, 6, h - 5)
      ..close();
    if (part > 0) {
      final level = h - 4 - (h - 12) * part;
      canvas.save();
      canvas.clipPath(glass);
      canvas.drawPath(
        Path()
          ..moveTo(0, level)
          ..quadraticBezierTo(w * 0.25, level - 5, w * 0.5, level)
          ..quadraticBezierTo(w * 0.75, level + 5, w, level)
          ..lineTo(w, h)
          ..lineTo(0, h)
          ..close(),
        Paint()..color = const Color(0xFF58B4E8),
      );
      canvas.restore();
    }
    canvas.drawPath(
      glass,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = edge.withValues(alpha: 0.6),
    );
  }

  @override
  bool shouldRepaint(_GlassPainter oldDelegate) =>
      oldDelegate.part != part || oldDelegate.edge != edge;
}

/// Shield with a cross, for the safety check.
class ShieldArt extends StatelessWidget {
  const ShieldArt({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(44, 52),
        painter: _ShieldPainter(),
      );
}

class _ShieldPainter extends CustomPainter {
  const _ShieldPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 50, size.height / 63);
    final shield = Path()
      ..moveTo(25, 0)
      ..lineTo(50, 9)
      ..lineTo(50, 30)
      ..cubicTo(50, 47, 39, 57, 25, 63)
      ..cubicTo(11, 57, 0, 47, 0, 30)
      ..lineTo(0, 9)
      ..close();
    canvas.drawPath(shield, Paint()..color = const Color(0xFF3A56C5));
    canvas.save();
    canvas.clipPath(shield);
    canvas.drawRect(
      const Rect.fromLTRB(25, 0, 50, 63),
      Paint()..color = AppTheme.navy.withValues(alpha: 0.4),
    );
    canvas.restore();
    final cross = Paint()
      ..color = Colors.white
      ..strokeWidth = 8
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(25, 18), const Offset(25, 42), cross);
    canvas.drawLine(const Offset(13, 30), const Offset(37, 30), cross);
  }

  @override
  bool shouldRepaint(_ShieldPainter oldDelegate) => false;
}

/// A box with a lid, for the medicine stock.
class StockArt extends StatelessWidget {
  const StockArt({super.key});

  @override
  Widget build(BuildContext context) => const CustomPaint(
        size: Size(52, 52),
        painter: _StockPainter(),
      );
}

class _StockPainter extends CustomPainter {
  const _StockPainter();

  @override
  void paint(Canvas canvas, Size size) {
    RRect box(double l, double t, double r, double b, double radius) =>
        RRect.fromLTRBR(l, t, r, b, Radius.circular(radius));
    canvas.drawRRect(
        box(4, 14, 48, 50, 7), Paint()..color = const Color(0xFFFFD36B));
    canvas.drawRRect(
        box(1, 4, 51, 19, 6), Paint()..color = const Color(0xFFF2B33D));
    final cross = Paint()
      ..color = Colors.white
      ..strokeWidth = 5
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(const Offset(26, 27), const Offset(26, 42), cross);
    canvas.drawLine(const Offset(18.5, 34.5), const Offset(33.5, 34.5), cross);
  }

  @override
  bool shouldRepaint(_StockPainter oldDelegate) => false;
}

/// One of the five mood faces, 0 (very bad) to 4 (very good).
class MoodFace extends StatelessWidget {
  const MoodFace({super.key, required this.index, this.size = 44});

  final int index;
  final double size;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(size: Size.square(size), painter: _FacePainter(index));
}

class _FacePainter extends CustomPainter {
  const _FacePainter(this.index);

  final int index;

  static const List<Color> _colors = [
    Color(0xFFF48A7C),
    Color(0xFFF8B177),
    Color(0xFFF9D871),
    Color(0xFFB5DB7E),
    Color(0xFF6FCBA4),
  ];

  /// How far the middle of the mouth is below (+) or above (-) its corners.
  static const List<double> _smile = [-9, -5, 0, 6, 11];

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 44);
    canvas.drawCircle(
        const Offset(22, 22), 21, Paint()..color = _colors[index]);
    final ink = Paint()..color = const Color(0xFF2A2030);
    canvas.drawCircle(const Offset(15, 18), 2.6, ink);
    canvas.drawCircle(const Offset(29, 18), 2.6, ink);
    final smile = _smile[index];
    final corner = 29 - smile / 4;
    canvas.drawPath(
      Path()
        ..moveTo(14.5, corner)
        ..quadraticBezierTo(22, corner + smile, 29.5, corner),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.6
        ..strokeCap = StrokeCap.round
        ..color = const Color(0xFF2A2030),
    );
  }

  @override
  bool shouldRepaint(_FacePainter oldDelegate) => oldDelegate.index != index;
}
