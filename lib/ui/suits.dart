import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/seed.dart';
import 'theme.dart';

/// The four suits as characters: how each is called and coloured.
extension SuitLook on Seed {
  /// Name of the suit, as in "Devi rispondere a Coppe".
  String get label => switch (this) {
        Seed.COINS => 'Denari',
        Seed.CUPS => 'Coppe',
        Seed.SWORDS => 'Spade',
        Seed.STICKS => 'Bastoni',
      };

  /// Name of its mascot.
  String get hero => switch (this) {
        Seed.COINS => 'Denaro',
        Seed.CUPS => 'Coppa',
        Seed.SWORDS => 'Spada',
        Seed.STICKS => 'Bastone',
      };

  Color get color => switch (this) {
        Seed.COINS => const Color(0xFFFFD233),
        Seed.CUPS => const Color(0xFFFF5A4A),
        Seed.SWORDS => const Color(0xFF4CC9FF),
        Seed.STICKS => const Color(0xFF35D67F),
      };

  /// The wall behind its mascot, and the rays painted on it.
  Color get wall => switch (this) {
        Seed.COINS => const Color(0xFFFF5A4A),
        Seed.CUPS => const Color(0xFFFFC21F),
        Seed.SWORDS => const Color(0xFFFF8F2E),
        Seed.STICKS => const Color(0xFF8B4DFF),
      };

  Color get rays => switch (this) {
        Seed.COINS => const Color(0xFFFF7A5C),
        Seed.CUPS => const Color(0xFFFFD95A),
        Seed.SWORDS => const Color(0xFFFFAB4A),
        Seed.STICKS => const Color(0xFFA26DFF),
      };
}

/// The order in which mascots are offered and handed out.
const mascotOrder = [Seed.COINS, Seed.CUPS, Seed.SWORDS, Seed.STICKS];

/// A different mascot for each of up to four players: [mine] for [me], the others in the order they sit.
/// The choice stays on this device: the server does not know about mascots, so each player sees their own.
Map<String, Seed> mascotsAt(Iterable<String> players, {required String? me, required Seed mine}) {
  final others = mascotOrder.where((seed) => seed != mine).toList();
  var next = 0;
  return {for (final name in players) name: name == me ? mine : others[next++ % others.length]};
}

/// Reads the path data of an SVG drawing: absolute M, L, H, V, Q, A and Z, which is all our artwork uses.
Path svgPath(String data) => _parsed.putIfAbsent(data, () => _parse(data));
final _parsed = <String, Path>{};
final _tokens = RegExp(r'[MLHVQAZ]|-?\d*\.?\d+');

Path _parse(String data) {
  final tokens = _tokens.allMatches(data).map((m) => m[0]!).toList();
  final path = Path();
  var i = 0;
  var command = '';
  var x = 0.0, y = 0.0;
  double number() => double.parse(tokens[i++]);
  while (i < tokens.length) {
    if (RegExp('[A-Z]').hasMatch(tokens[i])) command = tokens[i++];
    switch (command) {
      case 'M':
        path.moveTo(x = number(), y = number());
        // More pairs after a move are lines
        command = 'L';
      case 'L':
        path.lineTo(x = number(), y = number());
      case 'H':
        path.lineTo(x = number(), y);
      case 'V':
        path.lineTo(x, y = number());
      case 'Q':
        final cx = number(), cy = number();
        path.quadraticBezierTo(cx, cy, x = number(), y = number());
      case 'A':
        final radius = Radius.elliptical(number(), number());
        final rotation = number(), large = number() == 1, clockwise = number() == 1;
        path.arcToPoint(Offset(x = number(), y = number()),
            radius: radius, rotation: rotation, largeArc: large, clockwise: clockwise);
      case 'Z':
        path.close();
    }
  }
  return path;
}

/// The simple drawing of each suit, on a 24 by 24 square.
final Map<Seed, List<Path>> _icons = {
  Seed.COINS: [
    Path()..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 9)),
    Path()..addOval(Rect.fromCircle(center: const Offset(12, 12), radius: 4)),
  ],
  Seed.CUPS: [svgPath('M5 4H19Q19 14 13.5 14.5V18H17V21H7V18H10.5V14.5Q5 14 5 4Z')],
  Seed.SWORDS: [svgPath('M12 1L15.5 5V15H20V18.5H14V22.5H10V18.5H4V15H8.5V5Z')],
  Seed.STICKS: [svgPath('M8 4Q12 0 16 4L14.5 21Q12 23 9.5 21Z'), svgPath('M15 8L19 5')],
};

void paintSuitIcon(Canvas canvas, Seed seed, {required Paint fill, Paint? stroke}) {
  for (final path in _icons[seed]!) {
    canvas.drawPath(path, fill);
    if (stroke != null) canvas.drawPath(path, stroke);
  }
}

/// The drawing of a suit in its colour, outlined.
class SuitIcon extends StatelessWidget {
  final Seed seed;
  final double size;

  const SuitIcon(this.seed, {super.key, required this.size});

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SuitPainter(seed), size: Size.square(size));
}

class _SuitPainter extends CustomPainter {
  final Seed seed;

  const _SuitPainter(this.seed);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 24, size.height / 24);
    paintSuitIcon(
      canvas,
      seed,
      fill: Paint()..color = seed.color,
      stroke: Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..color = AppColors.ink,
    );
  }

  @override
  bool shouldRepaint(_SuitPainter old) => old.seed != seed;
}

/// Wallpaper of the four suits, behind every screen.
class SuitWallpaper extends StatelessWidget {
  const SuitWallpaper({super.key});

  @override
  Widget build(BuildContext context) =>
      const RepaintBoundary(child: CustomPaint(painter: _WallpaperPainter(), size: Size.infinite));
}

class _WallpaperPainter extends CustomPainter {
  const _WallpaperPainter();

  static const _tile = Size(120, 80);
  static const _spots = {
    Seed.COINS: Offset(4, 4),
    Seed.SWORDS: Offset(64, 4),
    Seed.CUPS: Offset(34, 44),
    Seed.STICKS: Offset(94, 44),
  };

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final fill = Paint()..color = Colors.white.withValues(alpha: 0.075);
    for (var top = 0.0; top < size.height; top += _tile.height) {
      for (var left = 0.0; left < size.width; left += _tile.width) {
        _spots.forEach((seed, spot) {
          canvas
            ..save()
            ..translate(left + spot.dx + 12, top + spot.dy + 12)
            ..rotate(-14 * math.pi / 180)
            ..translate(-12, -12);
          paintSuitIcon(canvas, seed, fill: fill);
          canvas.restore();
        });
      }
    }
  }

  @override
  bool shouldRepaint(_WallpaperPainter old) => false;
}
