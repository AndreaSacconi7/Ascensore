import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/load.dart';
import '../../model/special_card.dart';
import '../../state/progress.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/sounds.dart';
import '../../ui/special_card_view.dart';
import '../../ui/theme.dart';
import 'menu_layout.dart';

/// Every special card, and the two the player brings to a match.
class CollectionPage extends StatelessWidget {
  const CollectionPage({super.key});

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<Progress>();
    final owned = progress.owned, deck = progress.deck;
    return MenuLayout(
      title: 'Il tuo mazzo',
      trailing: Pill(
        text: '${owned.length}/${SpecialCard.values.length}',
        semanticLabel: '${owned.length} carte su ${SpecialCard.values.length}',
      ),
      header: _Deck(deck),
      children: [
        ThreeColumns(
          builder: (context, width) => [
            for (final card in [
              ...SpecialCard.values.where(owned.contains),
              ...SpecialCard.values.where((card) => !owned.contains(card)),
            ])
              _CollectionCard(
                card: card,
                width: width,
                owned: owned.contains(card),
                inDeck: deck.contains(card),
              ),
          ],
        ),
      ],
    );
  }
}

class _Deck extends StatelessWidget {
  final List<SpecialCard> deck;

  const _Deck(this.deck);

  @override
  Widget build(BuildContext context) {
    return InkBox(
      border: 4,
      radius: 20,
      padding: const EdgeInsets.all(12),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = math.min(96.0, constraints.maxWidth * 0.28);
          return Row(
            spacing: 12,
            children: [
              for (var i = 0; i < Progress.deckSize; i++)
                if (i < deck.length)
                  Tappable(
                    label: '${deck[i].label}, nel mazzo',
                    onTap: () => showCardSheet(context, deck[i]),
                    child: SpecialCardView(deck[i], width: width),
                  )
                else
                  EmptySlot(width: width),
              Expanded(
                child: Text.rich(
                  TextSpan(
                    children: [
                      const TextSpan(
                          text: 'Ne porti due nella modalità Speciale. Dopo l\'uso si ricaricano in partita: '),
                      WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: Drawing.icon(GameIcon.bolt, size: 17),
                      ),
                      const TextSpan(text: ' dice in quanti piani.'),
                    ],
                  ),
                  style: AppText.body(14, color: AppColors.soft, height: 1.3),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  final SpecialCard card;
  final double width;
  final bool owned;
  final bool inDeck;

  const _CollectionCard({required this.card, required this.width, required this.owned, required this.inDeck});

  @override
  Widget build(BuildContext context) {
    final view = SpecialCardView(card, width: width);
    return Tappable(
      label: '${card.label}, ${card.rarity.label}${owned ? (inDeck ? ', nel mazzo' : '') : ', da sbloccare'}',
      onTap: () => showCardSheet(context, card),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.topCenter,
        children: [
          owned ? view : Unlit(child: view),
          if (inDeck) const Positioned(top: -7, child: InkTag('Nel mazzo', color: AppColors.green)),
          if (!owned) Positioned(top: -8, child: Drawing.icon(GameIcon.lock, size: 32)),
        ],
      ),
    );
  }
}

/// What a special card does; how to get it, or its place in the deck.
Future<void> showCardSheet(BuildContext context, SpecialCard card) => showPaper<void>(
      context,
      label: card.label,
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PaperTitle(card.label),
          Row(
            spacing: 14,
            children: [
              SpecialCardView(card, width: 104),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 6,
                  children: [RarityTag(card.rarity), Text(card.text)],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          PaperNote('Si usa ${card.when}. Si ricarica in ${card.load} piani.'),
          const SizedBox(height: 12),
          _DeckChoice(card),
          const SizedBox(height: 4),
        ],
      ),
    );

class _DeckChoice extends StatelessWidget {
  final SpecialCard card;

  const _DeckChoice(this.card);

  @override
  Widget build(BuildContext context) {
    final progress = context.read<Progress>();
    void change(VoidCallback apply) {
      context.read<Sounds>().play(Sound.card);
      Navigator.of(context).pop();
      apply();
    }

    if (!progress.owned.contains(card)) {
      final floor = palaceFloors.indexWhere((floor) => floor.card == card) + 1;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 6,
        children: [
          Text('Come sbloccarla', style: AppText.show(19, color: AppColors.ink)),
          Text(
            floor > 0
                ? 'Raggiungi il piano $floor del palazzo, oppure trovala nei carichi o nello shop.'
                : 'Trovala nei carichi o nello shop.',
          ),
        ],
      );
    }
    if (progress.deck.contains(card)) {
      return AppButton(
        label: 'Togli dal mazzo',
        color: ButtonColor.red,
        onPressed: () => change(() => progress.removeFromDeck(card)),
      );
    }
    if (progress.deck.length < Progress.deckSize) {
      return AppButton(
        label: 'Metti nel mazzo',
        color: ButtonColor.green,
        onPressed: () => change(() => progress.addToDeck(card)),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 7,
      children: [
        Text('Al posto di quale?', style: AppText.show(19, color: AppColors.ink)),
        Row(
          spacing: 12,
          children: [
            for (final other in progress.deck)
              Expanded(
                child: AppButton(
                  label: other.label,
                  color: ButtonColor.green,
                  onPressed: () => change(() => progress.addToDeck(card, instead: other)),
                ),
              ),
          ],
        ),
      ],
    );
  }
}
