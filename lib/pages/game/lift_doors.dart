import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/game.dart';
import '../../model/game_rules.dart';
import '../../model/my_self_player.dart';
import '../../model/player.dart';
import '../../model/player_state.dart';
import '../../model/seed.dart';
import '../../model/set_result_animation_state.dart';
import '../../model/special_card.dart';
import '../../state/match_controller.dart';
import '../../state/pace.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/game_widgets.dart';
import '../../ui/mascot.dart';
import '../../ui/sounds.dart';
import '../../ui/special_card_view.dart';
import '../../ui/theme.dart';
import 'special_cards.dart';

enum _Plate { none, results, ride }

/// The lift doors over the table. They close on the last trick of a hand and show its results, then the ride to the
/// next floor, and open on the new cards. A match starts behind them too.
class LiftDoors extends StatefulWidget {
  final MatchController match;
  final Game game;
  final MySelfPlayer me;
  final Map<String, Seed> mascots;

  const LiftDoors({super.key, required this.match, required this.game, required this.me, required this.mascots});

  @override
  State<LiftDoors> createState() => _LiftDoorsState();
}

class _LiftDoorsState extends State<LiftDoors> {
  bool _shut = false;
  _Plate _plate = _Plate.none;
  Timer? _next;

  // The match changes in place, so the last state seen is remembered here
  bool _hadResult = false;

  bool get _hasResult => widget.match.lastSetResult != SetResultAnimationState.none;

  // Someone has already bet: the player is coming back to a hand in progress, or others are quicker
  bool get _handStarted =>
      widget.game.round > 0 ||
      widget.game.players.any((p) => p.hasBet || p.playedCard != null) ||
      // Or a special card comes before the bets
      widget.match.specialInUse != null ||
      widget.me.playerState == PlayerState.SPECIAL;

  @override
  void initState() {
    super.initState();
    if (!_handStarted) _ride();
  }

  @override
  void didUpdateWidget(LiftDoors oldWidget) {
    super.didUpdateWidget(oldWidget);
    final hasResult = _hasResult;
    if (hasResult && !_hadResult) {
      _after(Pace.lastTrick, _closeOnResults);
    } else if (!hasResult && _hadResult) {
      _ride();
    } else if (_plate == _Plate.ride && _handStarted) {
      _open();
    }
    _hadResult = hasResult;
  }

  @override
  void dispose() {
    _next?.cancel();
    super.dispose();
  }

  void _after(Duration time, VoidCallback step) {
    _next?.cancel();
    _next = Timer(time, () => setState(step));
  }

  void _closeOnResults() {
    _shut = true;
    _plate = _Plate.none;
    _after(ClosedDoors.travel, () {
      _plate = _Plate.results;
      final won = widget.match.lastSetResult == SetResultAnimationState.win;
      context.read<Sounds>().play(won ? Sound.bell : Sound.miss);
    });
  }

  void _ride() {
    _shut = true;
    _plate = _Plate.ride;
    final sounds = context.read<Sounds>()..play(Sound.ride);
    const arrival = Duration(milliseconds: 950);
    _after(arrival, () {
      sounds.play(Sound.bell);
      _after(Pace.ride(toTop: widget.game.isPeakSet) - arrival, _open);
    });
  }

  void _open() {
    _next?.cancel();
    _shut = false;
    _plate = _Plate.none;
  }

  @override
  Widget build(BuildContext context) {
    final setNumber = widget.game.setNumber;
    return IgnorePointer(
      ignoring: !_shut,
      child: Stack(
        children: [
          Positioned.fill(child: ClosedDoors(shut: _shut)),
          if (_plate != _Plate.none)
            Positioned.fill(
              child: SafeArea(
                minimum: const EdgeInsets.all(16),
                child: Center(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: PopIn(
                      key: ValueKey((_plate, setNumber)),
                      duration: const Duration(milliseconds: 250),
                      child: BrassPlate(
                        child: _plate == _Plate.ride
                            ? _RidePlate(
                                setNumber: setNumber,
                                maxHandSize: widget.game.maxHandSize,
                                specialCards: widget.game.specialCards,
                              )
                            : _ResultsPlate(
                                match: widget.match, game: widget.game, me: widget.me, mascots: widget.mascots),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The two doors, sliding in from the sides when [shut].
class ClosedDoors extends StatelessWidget {
  final bool shut;

  const ClosedDoors({super.key, this.shut = true});

  /// The time they take to close or open.
  static const travel = Duration(milliseconds: 360);

  @override
  Widget build(BuildContext context) {
    return ClipRect(
      child: GestureDetector(
        // Nothing gets through closed doors
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        excludeFromSemantics: true,
        child: Row(
          children: [
            Expanded(child: _Door(shut: shut, left: true)),
            Expanded(child: _Door(shut: shut, left: false)),
          ],
        ),
      ),
    );
  }
}

class _Door extends StatelessWidget {
  final bool shut;
  final bool left;

  const _Door({required this.shut, required this.left});

  @override
  Widget build(BuildContext context) {
    return AnimatedSlide(
      duration: ClosedDoors.travel,
      curve: const Cubic(0.6, 0, 0.6, 1),
      offset: Offset(shut ? 0 : (left ? -1.02 : 1.02), 0),
      child: RepaintBoundary(child: CustomPaint(painter: _DoorPainter(left: left), size: Size.infinite)),
    );
  }
}

class _DoorPainter extends CustomPainter {
  final bool left;

  const _DoorPainter({required this.left});

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final ink = Paint()..color = AppColors.ink;
    canvas
      ..drawRect(
        rect,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFD92F31), Color(0xFFFF5A4A), Color(0xFFE23A34)],
            stops: [0, 0.45, 1],
          ).createShader(rect),
      )
      // The edge where the doors meet
      ..drawRect(Rect.fromLTWH(left ? size.width - 4 : 0, 0, 4, size.height), ink);

    const top = Radius.circular(90), bottom = Radius.circular(14);
    final panel = RRect.fromRectAndCorners(
      const EdgeInsets.symmetric(horizontal: 18, vertical: 22).deflateRect(rect),
      topLeft: top,
      topRight: top,
      bottomLeft: bottom,
      bottomRight: bottom,
    ).scaleRadii();
    final inside = panel.deflate(5);
    canvas
      ..drawRRect(panel, ink)
      ..save()
      ..clipRRect(inside)
      ..drawPaint(Paint()..color = AppColors.redDeep);
    final slat = Paint()..color = const Color(0xFFCF2C33);
    for (var y = inside.bottom - 80; y > inside.top - 80; y -= 80) {
      canvas.drawRect(Rect.fromLTWH(inside.left, y, inside.width, 40), slat);
    }
    canvas
      ..restore()
      ..drawDRRect(inside, inside.deflate(5), Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(_DoorPainter old) => old.left != left;
}

/// What is written on the closed doors.
class BrassPlate extends StatelessWidget {
  final Widget child;

  const BrassPlate({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 344,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(30)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: BorderRadius.circular(26),
          border: Border.all(color: AppColors.gold, width: 6),
        ),
        child: child,
      ),
    );
  }
}

/// The floor counter rolling to the next hand.
class _RidePlate extends StatelessWidget {
  final int setNumber;
  final int maxHandSize;
  final bool specialCards;

  const _RidePlate({required this.setNumber, required this.maxHandSize, required this.specialCards});

  static const _digit = 130.0;

  @override
  Widget build(BuildContext context) {
    final floor = GameRules.handSize(setNumber - 1, maxHandSize);
    final from = setNumber == 1 ? 'T' : '${GameRules.handSize(setNumber - 2, maxHandSize)}';
    final up = setNumber <= maxHandSize;
    final totalSets = 2 * maxHandSize - 1;
    final top = floor == maxHandSize;
    // Going up the numbers come down, as seen from the cabin
    final column = up ? ['$floor', from] : [from, '$floor'];
    return Semantics(
      liveRegion: true,
      child: Column(
        children: [
          Semantics(
            label: 'Piano $floor',
            excludeSemantics: true,
            child: SizedBox(
              height: _digit,
              child: ClipRect(
                child: TweenAnimationBuilder<double>(
                  tween: Tween(begin: up ? 1 : 0, end: up ? 0 : 1),
                  duration: const Duration(milliseconds: 850),
                  curve: const Interval(0.12, 1, curve: Cubic(0.6, 0, 0.3, 1)),
                  builder: (context, scrolled, child) =>
                      Transform.translate(offset: Offset(0, -_digit * scrolled), child: child),
                  child: OverflowBox(
                    maxHeight: _digit * 2,
                    alignment: Alignment.topCenter,
                    child: Column(
                      children: [
                        for (final digit in column)
                          SizedBox(
                            height: _digit,
                            child: Center(
                              child: Text(
                                digit,
                                textScaler: TextScaler.noScaling,
                                style: AppText.show(120, color: AppColors.gold, height: 1),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
          Text(
            top
                ? 'Ultimo piano!'
                : setNumber == totalSets
                    ? 'Ultima mano!'
                    : up
                        ? 'Si sale'
                        : 'Si scende',
            textAlign: TextAlign.center,
            style: AppText.show(32),
          ),
          const SizedBox(height: 6),
          Text(
            top
                ? '${specialCards ? 'Carte speciali tutte cariche! ' : ''}La briscola la decide la prima carta di ogni presa.'
                : '${floor == 1 ? '1 carta' : '$floor carte'} a testa, mano $setNumber di $totalSets',
            textAlign: TextAlign.center,
            style: AppText.body(16, color: AppColors.soft),
          ),
        ],
      ),
    );
  }
}

/// How the hand went for everyone, in order of score.
class _ResultsPlate extends StatelessWidget {
  final MatchController match;
  final Game game;
  final MySelfPlayer me;
  final Map<String, Seed> mascots;

  const _ResultsPlate({required this.match, required this.game, required this.me, required this.mascots});

  @override
  Widget build(BuildContext context) {
    final won = match.lastSetResult == SetResultAnimationState.win;
    final ranking = game.players.where((p) => match.lastSetDeltas.containsKey(p.nickname)).toList()
      ..sort((a, b) => b.score.compareTo(a.score));
    final recharged = me.specials.where((held) => held.waitBefore > 0).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          liveRegion: true,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              won
                  ? 'Din don! Centrata'
                  : me.effect == SpecialCard.brake
                      ? 'Freno tirato!'
                      : 'Bloccato tra i piani',
              style: AppText.show(32),
            ),
          ),
        ),
        const SizedBox(height: 14),
        for (final player in ranking) ...[_row(player), const SizedBox(height: 8)],
        if (match.lastSetCoins > 0)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              spacing: 6,
              children: [
                Drawing.icon(GameIcon.coin, size: 26),
                Text('+${match.lastSetCoins}', style: AppText.show(17, color: const Color(0xFFFFE468))),
              ],
            ),
          ),
        if (recharged.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                spacing: 18,
                children: [
                  for (final held in recharged)
                    Row(
                      spacing: 8,
                      children: [
                        ChargingCard(held, width: 40),
                        Text(held.isCharged ? 'Carica!' : 'Ancora ${held.wait}', style: AppText.show(17)),
                      ],
                    ),
                ],
              ),
            ),
          ),
        const SizedBox(height: 6),
        AppButton(
          label: '${game.setNumber <= game.maxHandSize ? 'Sali al' : 'Scendi al'} ${game.set}',
          onPressed: match.skipSetResult,
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _row(Player player) {
    final delta = match.lastSetDeltas[player.nickname] ?? 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(5, 5, 10, 5),
      decoration: BoxDecoration(
        color: player == me ? AppColors.blue : const Color(0xFF2A2070),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        spacing: 8,
        children: [
          PlayerAvatar(
            player: player,
            mascot: mascots[player.nickname] ?? Seed.COINS,
            mood: delta > 0 ? Mood.happy : Mood.sad,
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(player.nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.show(18)),
                Text('${player.score} pt', style: AppText.body(14, color: AppColors.soft, height: 1.2)),
              ],
            ),
          ),
          BetLamp(player),
          SizedBox(
            width: 54,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(
                '${delta > 0 ? '+' : (delta < 0 ? '−' : '')}${delta.abs()}',
                style: AppText.show(22, color: delta > 0 ? AppColors.gain : AppColors.loss),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
