import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/seed.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/mascot.dart';
import '../ui/sounds.dart';
import '../ui/suits.dart';
import '../ui/theme.dart';

/// The lift of the home under the sign with the name of the game: the player's mascot waits inside, and the doors close
/// and open again to change it.
class MascotLift extends StatefulWidget {
  const MascotLift({super.key});

  @override
  State<MascotLift> createState() => _MascotLiftState();
}

class _MascotLiftState extends State<MascotLift> {
  bool _shut = false;

  Future<void> _change(int step) async {
    if (_shut) return;
    final settings = context.read<Settings>();
    context.read<Sounds>().play(Sound.card);
    setState(() => _shut = true);
    await Future<void>.delayed(const Duration(milliseconds: 260));
    if (!mounted) return;
    final next = (mascotOrder.indexOf(settings.mascot) + step) % mascotOrder.length;
    settings.mascot = mascotOrder[next];
    setState(() => _shut = false);
  }

  @override
  Widget build(BuildContext context) {
    final mascot = context.select<Settings, Seed>((s) => s.mascot);
    return LayoutBuilder(
      builder: (context, constraints) {
        final signWidth = math.min(constraints.maxWidth * 0.86, 340.0);
        return Stack(
          alignment: Alignment.topCenter,
          children: [
            // Behind the sign at the top, and behind the name at the bottom
            Positioned(
              top: LogoSign.heightFor(signWidth) - 14,
              bottom: 38,
              width: math.min(constraints.maxWidth * 0.76, 310),
              child: _Shaft(mascot: mascot, shut: _shut),
            ),
            LogoSign(width: signWidth),
            Positioned(
              bottom: 0,
              child: Row(
                spacing: 10,
                children: [
                  SquareButton(
                    icon: Icons.play_arrow_rounded,
                    iconScale: 0.8,
                    mirrored: true,
                    color: ButtonColor.sky,
                    tooltip: 'Personaggio precedente',
                    onPressed: () => _change(-1),
                  ),
                  Container(
                    width: 150,
                    height: 46,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(12)),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Semantics(liveRegion: true, child: Text(mascot.hero, style: AppText.show(26))),
                    ),
                  ),
                  SquareButton(
                    icon: Icons.play_arrow_rounded,
                    iconScale: 0.8,
                    color: ButtonColor.sky,
                    tooltip: 'Personaggio successivo',
                    onPressed: () => _change(1),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// A brass arch around the mascot's room.
class _Shaft extends StatelessWidget {
  final Seed mascot;
  final bool shut;

  const _Shaft({required this.mascot, required this.shut});

  @override
  Widget build(BuildContext context) {
    Widget frame(Color color, double top, double bottom, EdgeInsets padding, Widget child) => Container(
          padding: padding,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.vertical(top: Radius.circular(top), bottom: Radius.circular(bottom)),
          ),
          child: child,
        );
    return frame(
      AppColors.ink,
      120,
      10,
      const EdgeInsets.all(5),
      frame(
        AppColors.goldLight,
        115,
        5,
        const EdgeInsets.all(4),
        frame(
          AppColors.amber,
          111,
          1,
          const EdgeInsets.fromLTRB(6, 6, 6, 0),
          frame(
            AppColors.ink,
            105,
            0,
            const EdgeInsets.fromLTRB(4, 4, 4, 0),
            ClipRRect(
              borderRadius: const BorderRadius.vertical(top: Radius.circular(101)),
              child: LayoutBuilder(builder: (context, constraints) => _room(constraints.biggest)),
            ),
          ),
        ),
      ),
    );
  }

  Widget _room(Size size) {
    return Stack(
      children: [
        Positioned.fill(child: RayWall(mascot)),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          height: size.height * 0.17,
          child: const DecoratedBox(
            decoration: BoxDecoration(
              color: Color(0xFF2A1C70),
              border: Border(top: BorderSide(color: AppColors.ink, width: 4)),
            ),
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          bottom: size.height * 0.04,
          height: math.min(size.height * 0.82, 300),
          child: _Bobbing(child: Mascot(mascot)),
        ),
        _door(size, left: true),
        _door(size, left: false),
      ],
    );
  }

  // Open, a door still shows its edge
  Widget _door(Size size, {required bool left}) {
    const edge = BorderSide(color: AppColors.ink, width: 4);
    return Positioned(
      left: left ? 0 : null,
      right: left ? null : 0,
      top: 0,
      bottom: 0,
      width: size.width / 2,
      child: AnimatedSlide(
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeIn,
        offset: Offset(shut ? 0 : (left ? -0.91 : 0.91), 0),
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFFE23A34), Color(0xFFFF5A4A)]),
            border: left ? const Border(right: edge) : const Border(left: edge),
          ),
        ),
      ),
    );
  }
}

/// Breathing on the spot, feet on the ground.
class _Bobbing extends StatefulWidget {
  final Widget child;

  const _Bobbing({required this.child});

  @override
  State<_Bobbing> createState() => _BobbingState();
}

class _BobbingState extends State<_Bobbing> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );
  late final Animation<double> _curve = CurvedAnimation(parent: _breath, curve: Curves.easeInOut);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath.reset();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Transform.scale(
        scaleX: 1 + 0.025 * _curve.value,
        scaleY: 1 - 0.03 * _curve.value,
        alignment: Alignment.bottomCenter,
        child: child,
      ),
      child: RepaintBoundary(child: widget.child),
    );
  }
}
