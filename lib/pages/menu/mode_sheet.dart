import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../model/card_game.dart';
import '../../model/seed.dart';
import '../../model/special_card.dart';
import '../../ui/components.dart';
import '../../ui/game_widgets.dart';
import '../../ui/special_card_view.dart';
import '../../ui/theme.dart';

/// The two special cards that stand for the mode: the player's, or two to give an idea.
List<SpecialCard> modeCards(List<SpecialCard> deck) =>
    deck.isEmpty ? const [SpecialCard.joker, SpecialCard.doubleRide] : deck;

/// With or without special cards: two lift doors to choose from. Gives back true for the mode with them.
Future<bool?> showModeSheet(BuildContext context, {required bool special, required List<SpecialCard> deck}) {
  return showPaper<bool>(
    context,
    label: 'Modalità',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PaperTitle('Modalità'),
        const SizedBox(height: 4),
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Expanded(
                child: _ModeDoor(
                  color: ButtonColor.classic,
                  selected: !special,
                  name: 'Classica',
                  text: 'Solo le 40 carte napoletane. Conta come leggi la mano.',
                  onTap: () => Navigator.of(context).pop(false),
                  cards: [
                    for (final card in const [
                      CardGame(Seed.CUPS, 10),
                      CardGame(Seed.COINS, 1),
                      CardGame(Seed.SWORDS, 3),
                    ])
                      Align(widthFactor: 0.62, child: PlayingCard(card: card, width: 46)),
                  ],
                ),
              ),
              Expanded(
                child: _ModeDoor(
                  color: ButtonColor.special,
                  selected: special,
                  name: 'Speciale',
                  text: 'Come la Classica, ma porti in partita 2 carte speciali.',
                  onTap: () => Navigator.of(context).pop(true),
                  cards: [
                    for (final card in modeCards(deck))
                      Align(widthFactor: 0.92, child: SpecialCardView(card, width: 60, mini: true)),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text('Online giochi con chi ha scelto la stessa modalità.'),
      ],
    ),
  );
}

class _ModeDoor extends StatelessWidget {
  final ButtonColor color;
  final bool selected;
  final String name;
  final String text;
  final List<Widget> cards;
  final VoidCallback onTap;

  const _ModeDoor({
    required this.color,
    required this.selected,
    required this.name,
    required this.text,
    required this.cards,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    const shape = BorderRadius.vertical(top: Radius.circular(90), bottom: Radius.circular(14));
    return Tappable(
      label: '$name. $text',
      selected: selected,
      onTap: onTap,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: AppColors.ink,
          borderRadius: shape,
          boxShadow: selected ? const [BoxShadow(color: AppColors.gold, spreadRadius: 5)] : null,
        ),
        child: Padding(
          padding: const EdgeInsets.all(4),
          child: Container(
            padding: const EdgeInsets.fromLTRB(7, 22, 7, 10),
            decoration: BoxDecoration(
              color: color.face,
              borderRadius: const BorderRadius.vertical(top: Radius.circular(86), bottom: Radius.circular(10)),
              border: Border.all(color: const Color(0x40FFFFFF), width: 4),
            ),
            child: Column(
              children: [
                SizedBox(
                  height: 90,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Row(
                      children: [
                        for (final (i, card) in cards.indexed)
                          Transform.rotate(
                            angle: cards.length == 1 ? 0 : (i / (cards.length - 1) - 0.5) * math.pi / 10,
                            child: card,
                          ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(name, size: 23)),
                const SizedBox(height: 6),
                Expanded(
                  child: Container(
                    alignment: Alignment.topCenter,
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(10)),
                    child: Text(text, textAlign: TextAlign.center, style: AppText.body(14, height: 1.3)),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
