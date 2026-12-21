import 'package:flutter/material.dart';
import 'package:side_effect_tracker/logic/body_map.dart';

/// A simple front view of the body made of tappable shapes (no image file needed).
/// The person's right side is on the left of the picture, like in a doctor's drawing.
class BodyFigure extends StatelessWidget {
  const BodyFigure({super.key, required this.selected, required this.onSelect});

  final BodyPart? selected;
  final ValueChanged<BodyPart> onSelect;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    // One tappable part: position and size on a 200 x 350 drawing.
    Widget part(BodyPart p, double left, double top, double w, double h,
        {bool round = false}) {
      final on = selected == p;
      return Positioned(
        left: left,
        top: top,
        width: w,
        height: h,
        child: Semantics(
          button: true,
          selected: on,
          label: p.label,
          child: GestureDetector(
            key: Key('bodyPart_${p.name}'),
            behavior: HitTestBehavior.opaque,
            onTap: () => onSelect(p),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              decoration: BoxDecoration(
                color: on ? colors.error : colors.secondaryContainer,
                border: Border.all(
                  color: on ? colors.error : colors.outline,
                  width: on ? 2 : 1,
                ),
                shape: round ? BoxShape.circle : BoxShape.rectangle,
                borderRadius: round ? null : BorderRadius.circular(18),
              ),
            ),
          ),
        ),
      );
    }

    return SizedBox(
      width: 200,
      height: 350,
      child: Stack(
        children: [
          part(BodyPart.head, 70, 0, 60, 60, round: true),
          part(BodyPart.chest, 48, 68, 104, 80),
          part(BodyPart.stomach, 54, 152, 92, 76),
          part(BodyPart.rightArm, 6, 72, 36, 150),
          part(BodyPart.leftArm, 158, 72, 36, 150),
          part(BodyPart.rightLeg, 54, 234, 44, 112),
          part(BodyPart.leftLeg, 102, 234, 44, 112),
        ],
      ),
    );
  }
}
