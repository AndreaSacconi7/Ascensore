import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/load.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/sounds.dart';
import '../../ui/special_card_view.dart';
import '../../ui/theme.dart';
import '../game/lift_doors.dart';

/// Something the lift brings to the player: the [drawing] of what arrives, and what is inside.
class Delivery {
  final Widget drawing;
  final String title;
  final List<GainedCard> cards;
  final int coins;

  const Delivery({required this.drawing, required this.title, this.cards = const [], this.coins = 0});
}

/// The doors close over the menu, the lift arrives, and they open on what the player got.
class DeliveryView extends StatefulWidget {
  final Delivery delivery;
  final VoidCallback onDone;

  const DeliveryView({super.key, required this.delivery, required this.onDone});

  @override
  State<DeliveryView> createState() => _DeliveryViewState();
}

class _DeliveryViewState extends State<DeliveryView> {
  bool _shut = false;
  bool _announced = false;
  bool _open = false;
  Timer? _next;

  @override
  void initState() {
    super.initState();
    final sounds = context.read<Sounds>();
    // Open for one frame, so that they can be seen closing
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _shut = true);
    });
    _after(ClosedDoors.travel, () {
      _announced = true;
      sounds.play(Sound.ride);
      _after(const Duration(seconds: 1), () {
        _shut = false;
        _announced = false;
        _open = true;
        sounds.play(Sound.bell);
      });
    });
  }

  void _after(Duration time, VoidCallback step) => _next = Timer(time, () => setState(step));

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        if (_open) Positioned.fill(child: _Contents(delivery: widget.delivery, onDone: widget.onDone)),
        Positioned.fill(child: IgnorePointer(ignoring: _open, child: ClosedDoors(shut: _shut))),
        if (_announced)
          Positioned.fill(
            child: SafeArea(
              minimum: const EdgeInsets.all(16),
              child: Center(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: PopIn(
                    duration: const Duration(milliseconds: 250),
                    child: BrassPlate(
                      child: Semantics(
                        liveRegion: true,
                        child: Column(
                          children: [
                            Bobbing(
                              duration: const Duration(milliseconds: 350),
                              child: SizedBox.square(dimension: 130, child: widget.delivery.drawing),
                            ),
                            const SizedBox(height: 6),
                            Text('Din don!', style: AppText.show(32)),
                            const SizedBox(height: 6),
                            Text('C\'è una consegna per te', style: AppText.body(16, color: AppColors.soft)),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

class _Contents extends StatelessWidget {
  final Delivery delivery;
  final VoidCallback onDone;

  const _Contents({required this.delivery, required this.onDone});

  @override
  Widget build(BuildContext context) {
    final cards = delivery.cards;
    final width = cards.length > 1 ? 158.0 : 200.0;
    return CustomPaint(
      painter: const _GoldenRays(),
      child: SafeArea(
        minimum: const EdgeInsets.all(14),
        child: Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: 362,
              child: Column(
                children: [
                  OutlinedText(delivery.title, size: 42, stroke: 8),
                  const SizedBox(height: 24),
                  if (cards.isNotEmpty) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 16,
                      children: [
                        for (final (i, gained) in cards.indexed)
                          _Rising(
                            delay: Duration(milliseconds: 150 + 250 * i),
                            child: _GainedCardView(gained: gained, width: width),
                          ),
                      ],
                    ),
                    const SizedBox(height: 20),
                  ],
                  if (delivery.coins > 0) ...[
                    RewardChip(drawing: Drawing.icon(GameIcon.coin), text: '+${delivery.coins}'),
                    const SizedBox(height: 20),
                  ],
                  AppButton(label: 'Continua', big: true, onPressed: onDone),
                  const SizedBox(height: 4),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _GainedCardView extends StatelessWidget {
  final GainedCard gained;
  final double width;

  const _GainedCardView({required this.gained, required this.width});

  @override
  Widget build(BuildContext context) {
    final twin = gained.twinCoins > 0;
    return SizedBox(
      width: width,
      child: Column(
        children: [
          Stack(
            clipBehavior: Clip.none,
            alignment: Alignment.topCenter,
            children: [
              SpecialCardView(gained.card, width: width),
              Positioned(
                top: -13,
                child: Transform.rotate(
                  angle: -4 * math.pi / 180,
                  child: InkTag(
                    twin ? 'Doppione: +${gained.twinCoins}' : 'Nuova!',
                    color: twin ? Colors.white : AppColors.green,
                    size: twin ? 15 : 18,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            gained.card.text,
            textAlign: TextAlign.center,
            style: AppText.body(16, color: AppColors.ink, height: 1.25),
          ),
        ],
      ),
    );
  }
}

/// Comes up from below after [delay], and overshoots a little.
class _Rising extends StatelessWidget {
  final Duration delay;
  final Widget child;

  const _Rising({required this.delay, required this.child});

  static const _climb = Duration(milliseconds: 450);

  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return child;
    final total = delay + _climb;
    final from = MediaQuery.sizeOf(context).height * 0.6;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 1, end: 0),
      duration: total,
      curve: Interval(delay.inMilliseconds / total.inMilliseconds, 1, curve: const Cubic(0.3, 1.5, 0.6, 1)),
      builder: (context, t, child) => Transform.translate(
        offset: Offset(0, from * t),
        child: Transform.scale(scale: 1 - 0.5 * t, child: child),
      ),
      child: child,
    );
  }
}

class _GoldenRays extends CustomPainter {
  const _GoldenRays();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPaint(Paint()..color = const Color(0xFFFFD95A));
    final circle = Rect.fromCircle(center: Offset(size.width / 2, size.height * 0.45), radius: size.longestSide);
    final rays = Paint()..color = const Color(0xFFFFC21F);
    const wedge = math.pi / 15;
    for (var i = 0; i < 15; i++) {
      canvas.drawArc(circle, -math.pi / 2 + (2 * i + 1) * wedge, wedge, true, rays);
    }
  }

  @override
  bool shouldRepaint(_GoldenRays old) => false;
}
