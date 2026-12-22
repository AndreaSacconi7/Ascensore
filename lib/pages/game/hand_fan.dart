import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../model/card_game.dart';
import '../../ui/game_widgets.dart';

/// Your hand as a fan. On your turn, tap a card to lift it and tap again to play it, or drag it onto
/// the table; cards you may not play (you must follow the lead seed) are dimmed, and shake their head if tapped.
class HandFan extends StatefulWidget {
  final List<CardGame> cards;
  final double cardWidth;
  final bool canPlay;
  final CardGame? lifted;
  final bool Function(CardGame card) isPlayable;
  final void Function(CardGame card) onLift;
  final void Function(CardGame card) onPlay;
  final void Function(CardGame card) onBlocked;

  const HandFan({
    super.key,
    required this.cards,
    required this.cardWidth,
    required this.canPlay,
    required this.lifted,
    required this.isPlayable,
    required this.onLift,
    required this.onPlay,
    required this.onBlocked,
  });

  // Room above the cards for a lifted one, and below them for the ones that lean
  static const _headroom = 24.0;
  static const _footroom = 12.0;

  static double heightFor(double cardWidth) => cardWidth / PlayingCard.aspectRatio + _headroom + _footroom;

  @override
  State<HandFan> createState() => _HandFanState();
}

class _HandFanState extends State<HandFan> with SingleTickerProviderStateMixin {
  late final AnimationController _shake;
  CardGame? _shaken;

  @override
  void initState() {
    super.initState();
    _shake = AnimationController(vsync: this, duration: const Duration(milliseconds: 300));
  }

  @override
  void dispose() {
    _shake.dispose();
    super.dispose();
  }

  void _tap(CardGame card) {
    if (!widget.canPlay) return;
    if (!widget.isPlayable(card)) {
      setState(() => _shaken = card);
      _shake.forward(from: 0);
      widget.onBlocked(card);
    } else if (widget.lifted == card) {
      widget.onPlay(card);
    } else {
      widget.onLift(card);
    }
  }

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    final width = widget.cardWidth;
    final n = cards.length;
    return SizedBox(
      height: HandFan.heightFor(width),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final step = math.min(width * 0.86, (constraints.maxWidth - width - 38) / math.max(1, n - 1));
          return Stack(
            clipBehavior: Clip.none,
            children: [
              for (var i = 0; i < n; i++)
                _card(
                  cards[i],
                  // Away from the middle, cards sit lower and lean out, like a fan held in hand
                  fromMiddle: i - (n - 1) / 2,
                  left: constraints.maxWidth / 2 - width / 2,
                  step: step,
                  drop: n > 5 ? 0.8 : 2,
                  lean: math.min(4, 18 / n) * math.pi / 180,
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _card(
    CardGame card, {
    required double fromMiddle,
    required double left,
    required double step,
    required double drop,
    required double lean,
  }) {
    final playable = !widget.canPlay || widget.isPlayable(card);
    final lifted = widget.canPlay && widget.lifted == card;
    final face = PlayingCard(card: card, width: widget.cardWidth, highlighted: lifted, dimmed: !playable);
    return AnimatedPositioned(
      key: ValueKey(card),
      duration: const Duration(milliseconds: 160),
      left: left + fromMiddle * step,
      top: HandFan._headroom + fromMiddle * fromMiddle * drop - (lifted ? HandFan._headroom : 0),
      child: AnimatedBuilder(
        animation: _shake,
        builder: (context, child) => Transform.translate(
          offset: Offset(card == _shaken ? -6 * math.sin(_shake.value * 2 * math.pi) : 0, 0),
          child: child,
        ),
        child: AnimatedScale(
          duration: const Duration(milliseconds: 160),
          scale: lifted ? 1.06 : 1,
          child: Transform.rotate(
            angle: fromMiddle * lean,
            alignment: Alignment.bottomCenter,
            child: Draggable<CardGame>(
              data: card,
              maxSimultaneousDrags: widget.canPlay && playable ? 1 : 0,
              feedback: Transform.scale(scale: 1.08, child: PlayingCard(card: card, width: widget.cardWidth)),
              childWhenDragging: Opacity(opacity: 0.25, child: face),
              child: MouseRegion(
                cursor: widget.canPlay && playable ? SystemMouseCursors.click : MouseCursor.defer,
                child: GestureDetector(onTap: () => _tap(card), child: face),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
