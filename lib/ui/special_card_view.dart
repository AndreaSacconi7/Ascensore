import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/special_card.dart';
import 'components.dart';
import 'drawings.dart';
import 'theme.dart';

extension RarityLook on Rarity {
  /// Two tones for the rays behind the drawing; the first is the colour of the rarity.
  (Color, Color) get tones => switch (this) {
        Rarity.common => (const Color(0xFF4CC9FF), const Color(0xFF2F9BE0)),
        Rarity.rare => (const Color(0xFFFFC21F), const Color(0xFFFF9F1A)),
        Rarity.epic => (const Color(0xFFC46BFF), const Color(0xFF9A45F0)),
      };
}

/// A special card: arched like the lift doors and coloured by rarity, with its name and the floors it takes to
/// recharge. The [mini] one is just the drawing.
class SpecialCardView extends StatelessWidget {
  final SpecialCard card;
  final double width;
  final bool mini;
  final bool showLoad;

  const SpecialCardView(this.card, {super.key, required this.width, this.mini = false, this.showLoad = true});

  static double heightFor(double width, {bool mini = false}) => width * (mini ? 6 / 5 : 6.7 / 5);

  @override
  Widget build(BuildContext context) {
    final height = heightFor(width, mini: mini);
    // The name takes the bottom of the card, on up to two lines
    final name = mini ? 0.0 : math.max(36.0, width * 0.235);
    return Semantics(
      label: mini ? card.label : '${card.label}, ricarica ${card.load} piani',
      excludeSemantics: true,
      child: SizedBox(
        width: width,
        height: height,
        child: CustomPaint(
          painter: _ArchPainter(card.rarity, border: mini ? 3 : 4, nameHeight: name),
          child: Stack(
            children: [
              Positioned(
                left: width * 0.14,
                right: width * 0.14,
                top: mini ? height * 0.1 : height * 0.08,
                bottom: mini ? height * 0.1 : name + height * 0.07,
                child: Drawing.special(card),
              ),
              if (!mini) ...[
                if (showLoad)
                  Positioned(
                    left: 5,
                    bottom: name - 4,
                    child: Row(
                      children: [
                        Drawing.icon(GameIcon.bolt, size: 19),
                        OutlinedText('${card.load}', size: 17),
                      ],
                    ),
                  ),
                Positioned(
                  left: 7,
                  right: 7,
                  bottom: 5,
                  height: name - 6,
                  child: Center(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: ConstrainedBox(
                        // Room for the longest word: on a smaller card the whole name shrinks
                        constraints: BoxConstraints(maxWidth: math.max(84, width - 14)),
                        child: Text(
                          card.label,
                          textAlign: TextAlign.center,
                          style: AppText.show(math.max(14, width * 0.095), height: 1.05),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

RRect _arch(Rect rect, {required double corner}) => RRect.fromRectAndCorners(
      rect,
      topLeft: Radius.elliptical(rect.width / 2, rect.height * 0.4),
      topRight: Radius.elliptical(rect.width / 2, rect.height * 0.4),
      bottomLeft: Radius.circular(corner),
      bottomRight: Radius.circular(corner),
    );

class _ArchPainter extends CustomPainter {
  final Rarity rarity;
  final double border;
  final double nameHeight;

  const _ArchPainter(this.rarity, {required this.border, required this.nameHeight});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ink = Paint()..color = AppColors.ink;
    final outer = _arch(rect, corner: nameHeight == 0 ? 8 : 12);
    final inner = outer.deflate(border);
    final (light, dark) = rarity.tones;
    canvas
      ..drawRRect(outer.shift(Offset(0, border)), ink)
      ..drawRRect(outer, ink)
      ..save()
      ..clipRRect(inner)
      ..drawPaint(Paint()..color = light);
    final rays = Rect.fromCircle(center: Offset(size.width / 2, size.height * 0.48), radius: size.longestSide);
    for (var i = 0; i < 10; i++) {
      canvas.drawArc(rays, -math.pi / 2 + (2 * i + 1) * math.pi / 10, math.pi / 10, true, Paint()..color = dark);
    }
    canvas
      ..drawDRRect(inner, inner.deflate(3), Paint()..color = const Color(0x80FFFFFF))
      ..drawRect(Rect.fromLTRB(0, size.height - nameHeight, size.width, size.height), ink)
      ..restore();
  }

  @override
  bool shouldRepaint(_ArchPainter old) => old.rarity != rarity || old.border != border || old.nameHeight != nameHeight;
}

/// A place in the deck with no card in it.
class EmptySlot extends StatelessWidget {
  final double width;
  final bool mini;

  const EmptySlot({super.key, required this.width, this.mini = false});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: width,
      height: SpecialCardView.heightFor(width, mini: mini),
      child: CustomPaint(
        painter: const _SlotPainter(),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text('+', style: AppText.show(30, color: AppColors.faint, height: 1)),
            if (!mini)
              Text(
                'Posto libero',
                textAlign: TextAlign.center,
                style: AppText.show(14, color: AppColors.faint, height: 1.05),
              ),
          ],
        ),
      ),
    );
  }
}

class _SlotPainter extends CustomPainter {
  const _SlotPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final shape = Path()..addRRect(_arch(Offset.zero & size, corner: 10).deflate(2));
    canvas.drawPath(shape, Paint()..color = const Color(0x1FFFFFFF));
    final dash = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = AppColors.ink;
    for (final line in shape.computeMetrics()) {
      for (var at = 0.0; at < line.length; at += 13) {
        canvas.drawPath(line.extractPath(at, at + 8), dash);
      }
    }
  }

  @override
  bool shouldRepaint(_SlotPainter old) => false;
}

/// Without colour and darker: a card that is not there to use.
class Unlit extends StatelessWidget {
  final double brightness;
  final Widget child;

  const Unlit({super.key, this.brightness = 0.6, required this.child});

  @override
  Widget build(BuildContext context) {
    final r = 0.2126 * brightness, g = 0.7152 * brightness, b = 0.0722 * brightness;
    return ColorFiltered(
      colorFilter: ColorFilter.matrix([
        r, g, b, 0, 0, //
        r, g, b, 0, 0, //
        r, g, b, 0, 0, //
        0, 0, 0, 1, 0, //
      ]),
      child: child,
    );
  }
}

/// A card brought to the match. While it recharges its colour climbs back from the bottom, over the floors left.
class ChargingCard extends StatelessWidget {
  final HeldSpecial held;
  final double width;

  const ChargingCard(this.held, {super.key, required this.width});

  @override
  Widget build(BuildContext context) {
    final card = SpecialCardView(held.card, width: width, mini: true);
    if (held.isCharged) return card;
    return Stack(
      alignment: Alignment.center,
      children: [
        Unlit(brightness: 0.45, child: card),
        ClipRect(clipper: _FromBottom(held.charge), child: ExcludeSemantics(child: card)),
        OutlinedText('${held.wait}', size: width * 0.58, stroke: 6),
      ],
    );
  }
}

class _FromBottom extends CustomClipper<Rect> {
  final double share;

  const _FromBottom(this.share);

  @override
  Rect getClip(Size size) => Rect.fromLTRB(-9, size.height * (1 - share), size.width + 9, size.height + 9);

  @override
  bool shouldReclip(_FromBottom old) => old.share != share;
}

/// Name of a rarity on its colour.
class RarityTag extends StatelessWidget {
  final Rarity rarity;

  const RarityTag(this.rarity, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: rarity.tones.$1,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Text(rarity.label, style: AppText.show(15, color: AppColors.ink, height: 1)),
    );
  }
}
