import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/seed.dart';
import 'suits.dart';
import 'theme.dart';

enum Mood { ok, happy, sad, focused }

/// One of the four suit characters, full figure or, with [bust], just the face for an avatar.
class Mascot extends StatelessWidget {
  final Seed seed;
  final Mood mood;
  final bool bust;

  const Mascot(this.seed, {super.key, this.mood = Mood.ok, this.bust = false});

  /// Width over height of the full figure.
  static const aspectRatio = 200 / 236;

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _MascotPainter(seed, mood, bust), size: Size.infinite);
}

class _MascotPainter extends CustomPainter {
  final Seed seed;
  final Mood mood;
  final bool bust;

  const _MascotPainter(this.seed, this.mood, this.bust);

  @override
  void paint(Canvas canvas, Size size) {
    final box = bust ? const Rect.fromLTWH(32, 26, 136, 126) : const Rect.fromLTWH(0, -2, 200, 236);
    final scale = math.min(size.width / box.width, size.height / box.height);
    canvas
      ..save()
      ..clipRect(Offset.zero & size)
      ..translate(size.width / 2, size.height / 2)
      ..scale(scale)
      ..translate(-box.center.dx, -box.center.dy);
    _Artist(canvas).draw(seed, mood, armsUp: !bust && mood == Mood.happy);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_MascotPainter old) => old.seed != seed || old.mood != mood || old.bust != bust;
}

// The drawings, on a 200 by 234 sheet
class _Artist {
  final Canvas canvas;

  _Artist(this.canvas);

  static const _yellow = Color(0xFFFFD233);
  static const _red = Color(0xFFFF4B3E);
  static const _blue = Color(0xFF2A52F0);
  static const _orange = Color(0xFFFFB31F);
  static const _brown = Color(0xFF8A4B22);

  Paint _line(Color color, double width) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..strokeWidth = width
    ..color = color;

  void _shape(Path path, Color fill, [double outline = 0]) {
    canvas.drawPath(path, Paint()..color = fill);
    if (outline > 0) canvas.drawPath(path, _line(AppColors.ink, outline));
  }

  void _path(String data, Color fill, [double outline = 0]) => _shape(svgPath(data), fill, outline);

  void _stroke(String data, Color color, double width) => canvas.drawPath(svgPath(data), _line(color, width));

  void _oval(double cx, double cy, double rx, double ry, Color fill, [double outline = 0]) =>
      _shape(Path()..addOval(Rect.fromCenter(center: Offset(cx, cy), width: rx * 2, height: ry * 2)), fill, outline);

  void _dot(double x, double y, double radius, Color fill, [double outline = 0]) =>
      _oval(x, y, radius, radius, fill, outline);

  void _limb(String data, Color color) {
    _stroke(data, AppColors.ink, 20);
    _stroke(data, color, 10);
  }

  void _glove(double x, double y) => _dot(x, y, 13, Colors.white, 5);

  // Pointing left or right of x
  void _shoe(double x, Color color, int side) =>
      _path('M${x - 14 * side} 228Q${x - 16 * side} 208 $x 209Q${x + 24 * side} 211 ${x + 24 * side} 228Z', color, 5);

  void _face(double x, double y, double scale, Mood mood) {
    canvas
      ..save()
      ..translate(x, y)
      ..scale(scale);
    final look = mood == Mood.sad ? 4.0 : 0.0;
    for (final (eye, pupil) in const [(-17.0, -13.0), (17.0, 19.0)]) {
      _oval(eye, 0, 13, 16, Colors.white, 5);
      _dot(pupil, 2 + look, 6.5, AppColors.ink);
      _dot(pupil + 2, -1 + look, 2.4, Colors.white);
    }
    _stroke(
        switch (mood) {
          Mood.ok => 'M-34-26L-9-19M34-30L9-22',
          Mood.happy => 'M-32-26Q-20-36-8-26M32-26Q20-36 8-26',
          Mood.sad => 'M-34-18L-10-28M34-18L10-28',
          Mood.focused => 'M-34-30L-7-16M34-30L7-16',
        },
        AppColors.ink,
        7);
    switch (mood) {
      case Mood.ok:
        _stroke('M-15 23Q4 36 20 18', AppColors.ink, 5);
      case Mood.happy:
        _path('M-21 18H21Q19 47 0 47Q-19 47-21 18Z', const Color(0xFF7A1030), 5);
        _path('M-17 20H17V26H-17Z', Colors.white);
        _path('M-11 41Q0 32 11 41Q0 48-11 41Z', const Color(0xFFFF7A8A));
      case Mood.sad:
        _stroke('M-14 34Q0 20 14 34', AppColors.ink, 5);
      case Mood.focused:
        _path('M-18 20H18V33H-18Z', Colors.white, 5);
        _stroke('M-6 20V33M6 20V33', AppColors.ink, 3);
    }
    canvas.restore();
  }

  void draw(Seed seed, Mood mood, {required bool armsUp}) {
    switch (seed) {
      case Seed.COINS:
        _coin(mood, armsUp);
      case Seed.CUPS:
        _cup(mood, armsUp);
      case Seed.SWORDS:
        _sword(mood, armsUp);
      case Seed.STICKS:
        _stick(mood, armsUp);
    }
  }

  // A sun with a moustache, like the ace of Denari
  void _coin(Mood mood, bool up) {
    _limb('M82 160L78 208', _blue);
    _limb('M118 160L122 208', _blue);
    _shoe(76, _red, -1);
    _shoe(124, _red, 1);
    _limb(up ? 'M40 108Q14 92 18 58' : 'M42 118Q10 126 22 156', _orange);
    _limb('M160 112Q190 98 184 66', _orange);
    for (var i = 0; i < 14; i++) {
      canvas
        ..save()
        ..translate(100, 102)
        ..rotate(i * 2 * math.pi / 14)
        ..translate(-100, -102);
      _path('M88 42L100 17L112 42Z', const Color(0xFFFF9F1A), 5);
      canvas.restore();
    }
    _dot(100, 102, 63, _yellow, 6);
    _path('M147 64A60 60 0 0 1 62 149A62 62 0 0 0 147 64Z', const Color(0xFFF5A300));
    _stroke('M56 84A48 48 0 0 1 88 55', const Color(0xFFFFF6BF), 7);
    _face(98, 96, 1.05, mood);
    _path('M98 116Q80 104 64 121Q82 131 98 121Q114 131 132 121Q116 104 98 116Z', const Color(0xFF6B2B12), 4);
    _glove(up ? 18 : 24, up ? 52 : 160);
    _glove(184, 60);
  }

  void _cup(Mood mood, bool up) {
    _limb('M86 176L82 208', _yellow);
    _limb('M114 176L118 208', _yellow);
    _shoe(78, _blue, -1);
    _shoe(122, _blue, 1);
    _limb(up ? 'M44 92Q12 78 20 44' : 'M44 84Q4 92 18 122Q28 136 52 126', _yellow);
    _limb(up ? 'M156 92Q188 78 180 44' : 'M156 84Q196 92 182 122Q172 136 148 126', _yellow);
    _path('M66 190Q70 170 92 164V148H108V164Q130 170 134 190Z', const Color(0xFFFFC21F), 6);
    _path('M36 44H164Q172 156 100 158Q28 156 36 44Z', _red, 6);
    _path('M161 48Q166 152 100 155Q142 134 138 48Z', const Color(0xFFC9242F));
    _stroke('M48 66Q48 96 56 112', const Color(0xFFFFB0A6), 7);
    _oval(100, 42, 67, 17, _yellow, 6);
    _oval(100, 42, 51, 9, const Color(0xFF7A1048), 4);
    _dot(82, 30, 6, const Color(0xFFD13C8A), 4);
    _dot(120, 22, 8, const Color(0xFFD13C8A), 4);
    _face(98, 94, 1.05, mood);
    if (up) {
      _glove(20, 38);
      _glove(180, 38);
    }
  }

  void _sword(Mood mood, bool up) {
    _limb('M90 176L82 208', _blue);
    _limb('M110 176L118 208', _blue);
    _shoe(78, _yellow, -1);
    _shoe(122, _yellow, 1);
    _limb(up ? 'M50 150Q14 134 20 94' : 'M50 152Q14 154 24 184', _yellow);
    _limb('M150 150Q186 134 180 98', _yellow);
    _path('M100 5L143 46V148H57V46Z', const Color(0xFF7BDCFF), 6);
    _path('M100 10L140 48V146H122V48Z', const Color(0xFF2F9BE0));
    _stroke('M68 54V88', Colors.white, 7);
    _path('M84 160H116V186Q100 198 84 186Z', _red, 6);
    _shape(Path()..addRRect(RRect.fromLTRBR(38, 142, 162, 166, const Radius.circular(12))), _yellow, 6);
    _dot(100, 154, 6, _red, 4);
    _face(98, 86, 1, mood);
    _glove(up ? 20 : 26, up ? 88 : 188);
    _glove(180, 92);
  }

  void _stick(Mood mood, bool up) {
    _limb('M86 176L80 208', _yellow);
    _limb('M114 176L120 208', _yellow);
    _shoe(76, _red, -1);
    _shoe(124, _red, 1);
    _limb(up ? 'M58 118Q18 104 22 64' : 'M58 118Q20 128 40 154', _brown);
    _limb('M142 116Q182 104 178 68', _brown);
    _path('M122 26Q132-4 162 6Q156 34 126 32Z', const Color(0xFF8CF06A), 5);
    _path('M50 58Q44 16 100 14Q156 16 150 58L132 178Q100 194 68 178Z', const Color(0xFF2FC473), 6);
    _path('M147 58L129 176Q116 182 102 184Q126 120 122 22Q152 28 147 58Z', const Color(0xFF158A55));
    _oval(100, 34, 40, 13, const Color(0xFFFFE2A0), 5);
    canvas.drawOval(
        Rect.fromCenter(center: const Offset(100, 34), width: 36, height: 10), _line(const Color(0xFFC98B3C), 4));
    _path('M71 150Q100 166 130 150L127 168Q100 182 73 168Z', _red, 5);
    _face(98, 88, 1.08, mood);
    _glove(up ? 22 : 44, up ? 58 : 156);
    _glove(178, 62);
  }
}

/// The wall of a mascot's room: rays opening from behind it.
class RayWall extends StatelessWidget {
  final Seed seed;

  const RayWall(this.seed, {super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _RayPainter(seed), size: Size.infinite);
}

class _RayPainter extends CustomPainter {
  final Seed seed;

  const _RayPainter(this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPaint(Paint()..color = seed.wall);
    final center = Offset(size.width / 2, size.height * 0.62);
    final circle = Rect.fromCircle(center: center, radius: size.longestSide * 1.2);
    final rays = Paint()..color = seed.rays;
    const wedge = 15 * math.pi / 180;
    for (var i = 0; i < 12; i++) {
      canvas.drawArc(circle, -math.pi / 2 + (2 * i + 1) * wedge, wedge, true, rays);
    }
  }

  @override
  bool shouldRepaint(_RayPainter old) => old.seed != seed;
}

/// Square portrait of a player: the face of their mascot, showing how the hand is going.
class MascotAvatar extends StatelessWidget {
  final Seed seed;
  final Mood mood;
  final double size;
  final bool faded;

  const MascotAvatar(this.seed, {super.key, this.mood = Mood.ok, this.size = 40, this.faded = false});

  @override
  Widget build(BuildContext context) {
    return Opacity(
      opacity: faded ? 0.45 : 1,
      child: Container(
        width: size,
        height: size,
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(11)),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(8),
          child: ColoredBox(color: seed.wall, child: Mascot(seed, mood: mood, bust: true)),
        ),
      ),
    );
  }
}
