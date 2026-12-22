import 'package:flutter/material.dart';

import '../model/card_game.dart';
import '../model/player.dart';
import '../model/player_state.dart';
import 'countdown.dart';
import 'mascot.dart';
import 'suits.dart';
import 'theme.dart';

/// Name of a card as players say it: "Asso di Coppe".
String cardName(CardGame card) {
  final value = switch (card.value) { 1 => 'Asso', 8 => 'Fante', 9 => 'Cavallo', 10 => 'Re', _ => '${card.value}' };
  return '$value di ${card.seed.label}';
}

/// A card of the Italian deck, outlined like everything else. [highlighted] puts a gold frame around it, [dimmed]
/// darkens one that may not be played.
class PlayingCard extends StatelessWidget {
  static const aspectRatio = 177 / 285;

  final CardGame card;
  final double width;
  final double border;
  final bool highlighted;
  final bool dimmed;

  const PlayingCard({
    super.key,
    required this.card,
    this.width = 60,
    this.border = 3,
    this.highlighted = false,
    this.dimmed = false,
  });

  @override
  Widget build(BuildContext context) {
    return CardFrame(
      width: width,
      border: border,
      highlighted: highlighted,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Padding(
            padding: EdgeInsets.all(width * 0.03),
            child: Image.asset(
              card.imagePath,
              fit: BoxFit.contain,
              filterQuality: FilterQuality.medium,
              semanticLabel: cardName(card),
            ),
          ),
          if (card.wild) Positioned(left: width * 0.03, bottom: width * 0.02, child: _WildStar(size: width * 0.38)),
          if (dimmed) const ColoredBox(color: Color(0x80120B3A)),
        ],
      ),
    );
  }
}

/// The mark of a card made by a joker, on the side that the next card in the hand leaves free.
class _WildStar extends StatelessWidget {
  final double size;

  const _WildStar({required this.size});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: const Color(0xFF9A45F0),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Icon(Icons.star_rounded, size: size * 0.72, color: Colors.white),
    );
  }
}

/// The outline, shadow and gold frame of a card, whatever is on it.
class CardFrame extends StatelessWidget {
  final double width;
  final double border;
  final Color color;
  final bool highlighted;
  final Widget child;

  const CardFrame({
    super.key,
    required this.width,
    this.border = 3,
    this.color = Colors.white,
    this.highlighted = false,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final radius = width * 0.12;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      width: width,
      height: width / PlayingCard.aspectRatio,
      padding: EdgeInsets.all(border),
      decoration: BoxDecoration(
        color: AppColors.ink,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: highlighted
            ? const [
                BoxShadow(color: AppColors.ink, spreadRadius: 6),
                BoxShadow(color: AppColors.gold, spreadRadius: 3),
              ]
            : [BoxShadow(color: AppColors.ink, offset: Offset(0, border))],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular((radius - border).clamp(1, 20)),
        child: ColoredBox(color: color, child: child),
      ),
    );
  }
}

/// Tricks taken out of the tricks bet, lit like a lamp: yellow while they can still be reached, green on target, red
/// once there are too many.
class BetLamp extends StatelessWidget {
  final Player player;

  const BetLamp(this.player, {super.key});

  @override
  Widget build(BuildContext context) {
    final won = player.roundsWon, bet = player.bet;
    final (color, ink) = switch (null) {
      _ when !player.hasBet => (const Color(0xFFAAB4E6), AppColors.ink),
      _ when won == bet => (AppColors.green, AppColors.ink),
      _ when won > bet => (AppColors.red, Colors.white),
      _ => (AppColors.gold, AppColors.ink),
    };
    return Semantics(
      label: player.hasBet ? '$won prese su $bet scommesse' : 'Nessuna scommessa',
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minWidth: 26),
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: AppColors.ink, width: 2),
        ),
        child: Text(
          player.hasBet ? '$won/$bet' : '–',
          textAlign: TextAlign.center,
          softWrap: false,
          style: AppText.show(15, color: ink),
        ),
      ),
    );
  }
}

/// How a player's mascot feels: pleased with a trick, upset once the bet is lost, focused on their turn.
Mood moodOf(Player player, {required String? trickWinner}) {
  if (trickWinner == player.nickname) return Mood.happy;
  if (player.hasBet && player.roundsWon > player.bet) return Mood.sad;
  if (player.playerState == PlayerState.BET || player.playerState == PlayerState.PUT) return Mood.focused;
  return Mood.ok;
}

/// The time left in a turn, as a bar that empties and turns red at the end.
class TurnClock extends StatefulWidget {
  final DateTime deadline;
  final Duration length;

  const TurnClock({super.key, required this.deadline, required this.length});

  @override
  State<TurnClock> createState() => _TurnClockState();
}

class _TurnClockState extends State<TurnClock> with SingleTickerProviderStateMixin {
  // Its value is the share of the turn still left
  // Not a decoration but a clock: it keeps its pace even with animations turned off
  late final AnimationController _left =
      AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve);

  static final _color = TweenSequence<Color?>([
    TweenSequenceItem(tween: ColorTween(begin: AppColors.red, end: AppColors.gold), weight: 30),
    TweenSequenceItem(tween: ConstantTween(AppColors.gold), weight: 70),
  ]);

  @override
  void initState() {
    super.initState();
    _run();
  }

  @override
  void didUpdateWidget(TurnClock oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.deadline != widget.deadline || oldWidget.length != widget.length) _run();
  }

  void _run() {
    final left = widget.deadline.difference(DateTime.now());
    _left.value = turnFractionLeft(widget.deadline, widget.length);
    if (left > Duration.zero) _left.animateBack(0, duration: left);
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 5,
      child: AnimatedBuilder(
        animation: _left,
        builder: (context, _) => FractionallySizedBox(
          alignment: Alignment.centerLeft,
          widthFactor: _left.value,
          child: ColoredBox(color: _color.transform(_left.value) ?? AppColors.gold),
        ),
      ),
    );
  }
}
