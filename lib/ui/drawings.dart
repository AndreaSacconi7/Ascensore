import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/load.dart';
import '../model/special_card.dart';
import 'suits.dart';
import 'theme.dart';

/// A small drawing of the game: special cards, loads and icons. They are written as SVG shapes, the same as in the
/// prototype, and outlined in ink.
class Drawing extends StatelessWidget {
  final String _shapes;
  final double _sheet;
  final double _stroke;
  final double? size;

  Drawing.special(SpecialCard card, {super.key, this.size})
      : _shapes = _specials[card]!,
        _sheet = 100,
        _stroke = 5;

  Drawing.load(LoadKind load, {super.key, this.size})
      : _shapes = _loads[load]!,
        _sheet = 100,
        _stroke = 5;

  Drawing.icon(GameIcon icon, {super.key, this.size})
      : _shapes = icon.shapes,
        _sheet = 24,
        _stroke = 2;

  @override
  Widget build(BuildContext context) => CustomPaint(
        painter: _DrawingPainter(_shapes, _sheet, _stroke),
        size: size == null ? Size.infinite : Size.square(size!),
      );
}

class _DrawingPainter extends CustomPainter {
  final String shapes;
  final double sheet;
  final double stroke;

  const _DrawingPainter(this.shapes, this.sheet, this.stroke);

  @override
  void paint(Canvas canvas, Size size) {
    final scale = size.shortestSide / sheet;
    canvas
      ..save()
      ..translate((size.width - sheet * scale) / 2, (size.height - sheet * scale) / 2)
      ..scale(scale);
    for (final shape in _shapesOf(shapes)) {
      shape.paint(canvas, stroke);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_DrawingPainter old) => old.shapes != shapes;
}

/// One shape, or a word, with its own colours. Without a stroke of its own it has the ink outline of the drawing.
class _Shape {
  final Path? path;
  final String? word;
  final Offset at;
  final double wordSize;
  final Color? fill;
  final Color? stroke;
  final double? strokeWidth;

  const _Shape(
      {this.path, this.word, this.at = Offset.zero, this.wordSize = 0, this.fill, this.stroke, this.strokeWidth});

  void paint(Canvas canvas, double defaultWidth) {
    final outline = stroke == null
        ? null
        : (Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth ?? defaultWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = stroke!);
    if (path case final path?) {
      if (fill != null) canvas.drawPath(path, Paint()..color = fill!);
      if (outline != null) canvas.drawPath(path, outline);
      return;
    }
    // Lettering stands on [at], centred, and is painted over its outline
    void letters(Paint paint) {
      final painter = TextPainter(
        text: TextSpan(
          text: word,
          style: TextStyle(fontFamily: AppText.showFamily, fontSize: wordSize, foreground: paint),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      final baseline = painter.computeDistanceToActualBaseline(TextBaseline.alphabetic);
      painter
        ..paint(canvas, at - Offset(painter.width / 2, baseline))
        ..dispose();
    }

    if (outline != null) letters(outline);
    letters(Paint()..color = fill!);
  }
}

final _read = <String, List<_Shape>>{};
final _tag = RegExp(r'<(/?\w+)([^>]*?)/?>([^<]*)');
final _attribute = RegExp(r'([\w-]+)="([^"]*)"');

/// Reads the few SVG elements the drawings use: path, rect, circle, text, and g for a rotated group.
List<_Shape> _shapesOf(String svg) => _read.putIfAbsent(svg, () {
      final shapes = <_Shape>[];
      Matrix4? group;
      for (final tag in _tag.allMatches(svg)) {
        final name = tag[1]!;
        final values = {for (final m in _attribute.allMatches(tag[2]!)) m[1]!: m[2]!};
        double number(String key, [double fallback = 0]) => double.parse(values[key] ?? '$fallback');
        final turn = _rotation(values['transform']);
        if (name == 'g' || name == '/g') {
          group = turn;
          continue;
        }
        if (name == '/text') continue;
        final path = switch (name) {
          'path' => svgPath(values['d']!),
          'circle' => Path()..addOval(Rect.fromCircle(center: Offset(number('cx'), number('cy')), radius: number('r'))),
          'rect' => Path()
            ..addRRect(RRect.fromRectAndRadius(
              Rect.fromLTWH(number('x'), number('y'), number('width'), number('height')),
              Radius.circular(number('rx')),
            )),
          _ => null,
        };
        final placed = [turn, group].nonNulls.fold(path, (path, matrix) => path?.transform(matrix.storage));
        shapes.add(_Shape(
          path: placed,
          word: name == 'text' ? tag[3] : null,
          at: Offset(number('x'), number('y')),
          wordSize: number('font-size'),
          fill: _color(values['fill'], missing: Colors.black),
          stroke: _color(values['stroke'], missing: AppColors.ink),
          strokeWidth: values.containsKey('stroke-width') ? number('stroke-width') : null,
        ));
      }
      return shapes;
    });

Color? _color(String? value, {required Color missing}) => switch (value) {
      null => missing,
      'none' => null,
      '#fff' => Colors.white,
      _ => Color(0xFF000000 | int.parse(value.substring(1), radix: 16)),
    };

// "rotate(degrees x y)"
Matrix4? _rotation(String? transform) {
  if (transform == null) return null;
  final [degrees, x, y] = transform.substring(7, transform.length - 1).split(' ').map(double.parse).toList();
  return Matrix4.translationValues(x, y, 0)
    ..rotateZ(degrees * math.pi / 180)
    ..multiply(Matrix4.translationValues(-x, -y, 0));
}

const _specials = {
  SpecialCard.doubleRide: '<path d="M14 40L34 18L54 40H44V58H24V40Z" fill="#2fd37f"/>'
      '<path d="M48 32L68 10L88 32H78V50H58V32Z" fill="#2fd37f"/>'
      '<text x="50" y="92" font-size="52" fill="#fff" stroke-width="10">x2</text>',
  SpecialCard.swap: '<rect x="14" y="26" width="32" height="48" rx="6" fill="#fff" transform="rotate(-10 30 50)"/>'
      '<rect x="54" y="26" width="32" height="48" rx="6" fill="#ffd233" transform="rotate(10 70 50)"/>'
      '<circle cx="29" cy="50" r="8" fill="#ff4b3e"/><circle cx="71" cy="50" r="8" fill="#2a52f0"/>'
      '<path d="M26 16Q50 2 74 14M66 5L76 15L64 21" fill="none" stroke-width="15"/>'
      '<path d="M26 16Q50 2 74 14M66 5L76 15L64 21" fill="none" stroke="#2fd37f" stroke-width="7"/>'
      '<path d="M74 86Q50 98 26 86M35 78L24 86L35 95" fill="none" stroke-width="15"/>'
      '<path d="M74 86Q50 98 26 86M35 78L24 86L35 95" fill="none" stroke="#ff4b3e" stroke-width="7"/>',
  SpecialCard.afterYou: '<path d="M24 48Q20 10 50 10Q80 10 76 48Z" fill="#2a52f0"/>'
      '<path d="M24 38Q50 46 76 38V50H24Z" fill="#ff4b3e"/>'
      '<path d="M8 48Q50 60 92 48Q98 60 82 62Q50 68 18 62Q2 60 8 48Z" fill="#2a52f0"/>'
      '<path d="M50 80Q36 66 16 80Q34 96 50 86Q66 96 84 80Q64 66 50 80Z" fill="#8a4b22"/>',
  SpecialCard.joker: '<path d="M22 70Q0 38 22 24Q42 34 48 70Z" fill="#2a52f0"/>'
      '<path d="M78 70Q100 38 78 24Q58 34 52 70Z" fill="#2fd37f"/>'
      '<path d="M32 70Q34 32 50 14Q66 32 68 70Z" fill="#ff4b3e"/>'
      '<rect x="16" y="66" width="68" height="18" rx="9" fill="#fff"/>'
      '<circle cx="22" cy="24" r="8" fill="#ffd233"/><circle cx="78" cy="24" r="8" fill="#ffd233"/>'
      '<circle cx="50" cy="13" r="8" fill="#ffd233"/>',
  SpecialCard.brake: '<rect x="12" y="54" width="76" height="38" rx="8" fill="#ffd233"/>'
      '<rect x="34" y="42" width="32" height="18" fill="#c9d2ee"/>'
      '<path d="M18 40Q18 10 50 10Q82 10 82 40Q82 48 74 48H26Q18 48 18 40Z" fill="#ff4b3e"/>'
      '<path d="M30 34Q32 20 46 19" fill="none" stroke="#ffb0a6"/>'
      '<text x="50" y="83" font-size="24" fill="#120b3a" stroke="none">STOP</text>',
  SpecialCard.peephole: '<circle cx="50" cy="50" r="42" fill="#f5a300"/><circle cx="50" cy="50" r="30" fill="#fff"/>'
      '<circle cx="50" cy="50" r="17" fill="#2f9be0"/>'
      '<circle cx="50" cy="50" r="8" fill="#120b3a" stroke="none"/>'
      '<circle cx="56" cy="43" r="4.5" fill="#fff" stroke="none"/>'
      '<path d="M20.5 45Q50 14 79.5 45Q50 32 20.5 45Z" fill="#ffd233"/>',
  SpecialCard.floorChange: '<rect x="20" y="5" width="60" height="90" rx="16" fill="#dfe5f7"/>'
      '<circle cx="50" cy="29" r="17" fill="#ffd233"/><circle cx="50" cy="71" r="17" fill="#ffd233"/>'
      '<path d="M42 33L50 22L58 33Z" fill="#120b3a"/><path d="M42 67L50 78L58 67Z" fill="#120b3a"/>',
  SpecialCard.outOfOrder: '<circle cx="50" cy="50" r="37" fill="#dfe5f7"/>'
      '<text x="50" y="65" font-size="42" fill="#59618a" stroke="none">3</text>'
      '<g transform="rotate(-24 50 50)"><rect x="3" y="39" width="94" height="22" fill="#ffd233"/>'
      '<path d="M14 61L26 39H38L26 61ZM40 61L52 39H64L52 61ZM66 61L78 39H90L78 61Z" fill="#120b3a" stroke="none"/>'
      '<rect x="3" y="39" width="94" height="22" fill="none"/></g>',
  SpecialCard.stairs: '<path d="M8 92V74H28V56H48V38H68V20H92V92Z" fill="#ffd233"/>'
      '<path d="M28 74V92M48 56V92M68 38V92" stroke="#f5a300"/>'
      '<path d="M8 92V74H28V56H48V38H68V20H92V92Z" fill="none"/>'
      '<path d="M10 46L40 16M22 12L42 14L44 34" fill="none" stroke-width="15"/>'
      '<path d="M10 46L40 16M22 12L42 14L44 34" fill="none" stroke="#ff4b3e" stroke-width="7"/>',
  SpecialCard.newBriscola: '<rect x="31" y="22" width="38" height="56" rx="7" fill="#fff"/>'
      '<path d="M50 34L61 50L50 66L39 50Z" fill="#ff4b3e"/>'
      '<path d="M14 62Q8 26 40 12M29 7L42 11L36 24" fill="none" stroke-width="15"/>'
      '<path d="M14 62Q8 26 40 12M29 7L42 11L36 24" fill="none" stroke="#ffd233" stroke-width="7"/>'
      '<path d="M86 38Q92 74 60 88M71 93L58 89L64 76" fill="none" stroke-width="15"/>'
      '<path d="M86 38Q92 74 60 88M71 93L58 89L64 76" fill="none" stroke="#ffd233" stroke-width="7"/>',
};

const _loads = {
  LoadKind.parcel: '<rect x="13" y="38" width="74" height="54" rx="5" fill="#d9954a"/>'
      '<rect x="8" y="26" width="84" height="20" rx="6" fill="#f0b76c"/>'
      '<path d="M43 26H57V92H43Z" fill="#ff4b3e"/>'
      '<path d="M50 26Q26 26 30 12Q42 6 50 26Q58 6 70 12Q74 26 50 26Z" fill="#ff4b3e"/>',
  LoadKind.suitcase: '<path d="M35 32V18Q35 10 43 10H57Q65 10 65 18V32" fill="none" stroke-width="13"/>'
      '<path d="M35 32V18Q35 10 43 10H57Q65 10 65 18V32" fill="none" stroke="#f5a300" stroke-width="5"/>'
      '<rect x="6" y="30" width="88" height="60" rx="11" fill="#2f9be0"/>'
      '<path d="M20 30H32V90H20ZM68 30H80V90H68Z" fill="#ffd233"/>'
      '<path d="M50 46L54 55L64 56L56 63L59 73L50 67L41 73L44 63L36 56L46 55Z" fill="#fff" stroke-width="4"/>',
  LoadKind.chest: '<path d="M8 50V36Q8 12 34 12H66Q92 12 92 36V50Z" fill="#a26dff"/>'
      '<rect x="8" y="48" width="84" height="44" rx="5" fill="#8b4dff"/>'
      '<path d="M22 14H34V92H22ZM66 14H78V92H66Z" fill="#ffd233"/><path d="M8 50H92" stroke-width="7"/>'
      '<rect x="39" y="40" width="22" height="26" rx="5" fill="#ffd233"/>'
      '<circle cx="50" cy="51" r="3.5" fill="#120b3a"/>',
};

/// Icons on a 24 by 24 square.
enum GameIcon {
  bolt('<path d="M13.5 1.5L4 14H10.5L9 22.5L20 9H13Z" fill="#ffd233"/>'),
  trophy('<path d="M6 5H2.5Q2.5 11 7 11.5M18 5H21.5Q21.5 11 17 11.5" fill="none" stroke-width="2.6"/>'
      '<path d="M6 2.5H18V9Q18 15 13.5 15.8V18H17V21.5H7V18H10.5V15.8Q6 15 6 9Z" fill="#ffd233"/>'
      '<path d="M12 5L13 7.5L15.5 7.7L13.6 9.4L14.2 12L12 10.6L9.8 12L10.4 9.4L8.5 7.7L11 7.5Z" fill="#fff" '
      'stroke="none"/>'),
  coin('<circle cx="12" cy="12" r="9" fill="#ffd233"/><circle cx="12" cy="12" r="4" fill="#ffd233"/>'),
  shop('<path d="M4 16.5Q4 7.5 12 7.5Q20 7.5 20 16.5Z" fill="#ffd233"/>'
      '<rect x="2" y="16.5" width="20" height="4.5" rx="1.5" fill="#ff4b3e"/>'
      '<circle cx="12" cy="5" r="2.5" fill="#ffd233"/>'),
  home('<path d="M4 22V11Q4 2 12 2Q20 2 20 11V22Z" fill="#ffd233"/>'
      '<path d="M7 22V11.5Q7 5.5 12 5.5Q17 5.5 17 11.5V22Z" fill="#ff4b3e"/><path d="M12 6V22"/>'),
  collection('<rect x="3" y="5" width="11" height="15" rx="2.5" fill="#4cc9ff" transform="rotate(-10 8 12)"/>'
      '<rect x="10" y="4.5" width="11" height="15" rx="2.5" fill="#a26dff" transform="rotate(8 15 12)"/>'
      '<path d="M15.5 8L16.5 10.7L19.3 11.2L17.2 13L17.7 15.8L15.2 14.4L12.7 15.4L13.5 12.7L11.7 10.5L14.5 '
      '10.5Z" fill="#fff" stroke="none"/>'),
  lock('<path d="M7 11V8Q7 3 12 3Q17 3 17 8V11" fill="none" stroke-width="6"/>'
      '<path d="M7 11V8Q7 3 12 3Q17 3 17 8V11" fill="none" stroke="#dfe5f7" stroke-width="2.5"/>'
      '<rect x="4" y="10.5" width="16" height="11" rx="2.5" fill="#ffd233"/>'
      '<path d="M12 15V17.5" stroke-width="3"/>');

  final String shapes;

  const GameIcon(this.shapes);
}
