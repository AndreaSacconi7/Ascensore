import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'suits.dart';
import 'theme.dart';

/// The brass half-dial above old lift doors: the needle points at the floor, that is the cards in each hand, and a
/// lamp shows whether the lift goes up or down.
class FloorDial extends StatelessWidget {
  final int floor;
  final int topFloor;
  final bool goingUp;
  final int setNumber;
  final int totalSets;

  const FloorDial({
    super.key,
    required this.floor,
    required this.topFloor,
    required this.goingUp,
    required this.setNumber,
    required this.totalSets,
  });

  static const aspectRatio = 200 / 122;

  static double _angle(num floor, int topFloor) =>
      (-76 + (floor - 1) * 152 / math.max(1, topFloor - 1)) * math.pi / 180;

  @override
  Widget build(BuildContext context) {
    final direction = floor == topFloor ? 'in cima' : (goingUp ? 'si sale' : 'si scende');
    return Tooltip(
      message: 'Mano $setNumber di $totalSets: $floor ${floor == 1 ? 'carta' : 'carte'} a testa',
      child: Semantics(
        label: 'Piano $floor, $direction, mano $setNumber di $totalSets',
        child: AspectRatio(
          aspectRatio: aspectRatio,
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: _angle(floor, topFloor)),
            duration: const Duration(milliseconds: 700),
            curve: Curves.easeOutBack,
            builder: (context, angle, _) => CustomPaint(painter: _DialPainter(floor, topFloor, goingUp, angle)),
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  final int floor;
  final int topFloor;
  final bool goingUp;
  final double needle;

  const _DialPainter(this.floor, this.topFloor, this.goingUp, this.needle);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 200);
    Paint outline(double width) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = width
      ..color = AppColors.ink;
    void shape(String data, Color fill, double width) {
      final path = svgPath(data);
      canvas.drawPath(path, Paint()..color = fill);
      if (width > 0) canvas.drawPath(path, outline(width));
    }

    shape('M4 104A96 96 0 0 1 196 104V112Q196 119 189 119H11Q4 119 4 112Z', AppColors.amber, 5);
    shape('M12 102A88 88 0 0 1 188 102V106H12Z', const Color(0xFFFFF3CF), 3);
    for (var number = 1; number <= topFloor; number++) {
      final angle = FloorDial._angle(number, topFloor) - math.pi / 2;
      final on = number == floor;
      _text(canvas, '$number', Offset(100 + 76 * math.cos(angle), 100 + 76 * math.sin(angle)), on ? 19 : 15,
          on ? AppColors.red : const Color(0xFF7A5A1C));
    }
    canvas
      ..save()
      ..translate(100, 104)
      ..rotate(needle)
      ..translate(-100, -104);
    shape('M94 100L100 44L106 100Z', AppColors.red, 3);
    canvas.restore();
    shape('M66 119Q66 80 100 80Q134 80 134 119Z', AppColors.ink, 0);
    _text(canvas, '$floor', const Offset(100, 102), 36, AppColors.gold);
    const off = Color(0xFFD8C48E);
    shape('M36 99L45 84L54 99Z', goingUp ? AppColors.green : off, 3);
    shape('M146 85L155 100L164 85Z', goingUp ? off : AppColors.green, 3);
  }

  void _text(Canvas canvas, String text, Offset center, double size, Color color) {
    final painter = TextPainter(
      text: TextSpan(text: text, style: AppText.show(size, color: color, height: 1)),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(canvas, center - painter.size.center(Offset.zero));
    painter.dispose();
  }

  @override
  bool shouldRepaint(_DialPainter old) =>
      old.floor != floor || old.topFloor != topFloor || old.goingUp != goingUp || old.needle != needle;
}
