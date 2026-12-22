import 'package:flutter/material.dart';

import '../../model/card_game.dart';
import '../../model/game_rules.dart';
import '../../model/player.dart';
import '../../model/player_state.dart';
import '../../model/seed.dart';
import '../../model/special_card.dart';
import '../../model/special_rules.dart';
import '../../state/match_controller.dart';
import '../../ui/components.dart';
import '../../ui/game_widgets.dart';
import '../../ui/mascot.dart';
import '../../ui/special_card_view.dart';
import '../../ui/suits.dart';
import '../../ui/theme.dart';
import 'bet_panel.dart';

/// What a special card does and, if it can be used now, the choices it asks for. Gives back the move, or null if the
/// player changed their mind.
Future<SpecialMove?> showSpecialSheet(
  BuildContext context, {
  required MatchController match,
  required Map<String, Seed> mascots,
  required HeldSpecial held,
  CardGame? lifted,
}) {
  final why = match.whyNotSpecial(held);
  final joker = why == null && held.card == SpecialCard.joker;
  return showPaper<SpecialMove>(
    context,
    label: held.card.label,
    // The joker has a lot to choose from: its button stays in view
    scrolls: !joker,
    builder: (context) => joker
        ? _JokerSheet(match: match, lifted: lifted)
        : Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              PaperTitle(held.card.label),
              Row(
                spacing: 14,
                children: [
                  SpecialCardView(held.card, width: 104),
                  Expanded(child: Text(held.card.text)),
                ],
              ),
              const SizedBox(height: 14),
              if (why != null) PaperNote(why) else _Choices(match: match, mascots: mascots, card: held.card),
              const SizedBox(height: 4),
            ],
          ),
  );
}

class _Choices extends StatelessWidget {
  final MatchController match;
  final Map<String, Seed> mascots;
  final SpecialCard card;

  const _Choices({required this.match, required this.mascots, required this.card});

  @override
  Widget build(BuildContext context) {
    void use(SpecialMove move) => Navigator.of(context).pop(move);
    final game = match.game!, me = match.me!;
    switch (card) {
      case SpecialCard.swap || SpecialCard.peephole:
        final opponents = game.players.where((p) => p != me && p.playerState != PlayerState.EXIT).toList();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Con chi?', style: AppText.show(19, color: AppColors.ink)),
            const SizedBox(height: 7),
            _Opponents(
              players: opponents,
              mascots: mascots,
              onPick: (player) => use(SpecialMove(card, target: player.nickname)),
            ),
          ],
        );
      case SpecialCard.floorChange:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Avevi detto ${me.bet}. Ora dici…', style: AppText.show(19, color: AppColors.ink)),
            const SizedBox(height: 7),
            Row(
              spacing: 12,
              children: [
                for (final bet in [me.bet - 1, me.bet + 1])
                  Expanded(
                    child: ChunkyButton(
                      color: ButtonColor.gold,
                      height: 64,
                      onPressed: bet < 0 || bet > game.set ? null : () => use(SpecialMove(card, bet: bet)),
                      child: OutlinedText(bet < 0 || bet > game.set ? '–' : '$bet', size: 32, stroke: 6),
                    ),
                  ),
              ],
            ),
          ],
        );
      case SpecialCard.outOfOrder:
        return _BanChoice(players: match.bannableOpponents, mascots: mascots, handSize: game.set);
      default:
        return AppButton(label: 'Usa', color: ButtonColor.green, onPressed: () => use(SpecialMove(card)));
    }
  }
}

/// One button for each opponent; the [selected] one is gold.
class _Opponents extends StatelessWidget {
  final List<Player> players;
  final Map<String, Seed> mascots;
  final Player? selected;
  final void Function(Player player) onPick;

  const _Opponents({required this.players, required this.mascots, this.selected, required this.onPick});

  @override
  Widget build(BuildContext context) {
    return Column(
      spacing: 9,
      children: [
        for (final player in players)
          ChunkyButton(
            color: player == selected ? ButtonColor.gold : ButtonColor.blue,
            height: 56,
            selected: selected == null ? null : player == selected,
            semanticLabel: player.nickname,
            padding: const EdgeInsets.symmetric(horizontal: 6),
            onPressed: () => onPick(player),
            child: Row(
              spacing: 9,
              children: [
                MascotAvatar(mascots[player.nickname] ?? Seed.COINS),
                Flexible(
                  child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(player.nickname, size: 19)),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

/// Who may not bet, and which number.
class _BanChoice extends StatefulWidget {
  final List<Player> players;
  final Map<String, Seed> mascots;
  final int handSize;

  const _BanChoice({required this.players, required this.mascots, required this.handSize});

  @override
  State<_BanChoice> createState() => _BanChoiceState();
}

class _BanChoiceState extends State<_BanChoice> {
  // With only one there is nobody to choose
  late Player? _player = widget.players.length == 1 ? widget.players.first : null;
  int? _number;

  @override
  Widget build(BuildContext context) {
    final player = _player, number = _number;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('A chi?', style: AppText.show(19, color: AppColors.ink)),
        const SizedBox(height: 7),
        _Opponents(
          players: widget.players,
          mascots: widget.mascots,
          selected: player,
          onPick: (player) => setState(() => _player = player),
        ),
        const PaperHeading('Quale numero?'),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            for (var value = 0; value <= widget.handSize; value++)
              FloorButton(
                value: value,
                size: 46,
                selected: number == value,
                onTap: () => setState(() => _number = value),
              ),
          ],
        ),
        const SizedBox(height: 14),
        AppButton(
          label: 'Metti fuori servizio',
          color: ButtonColor.green,
          onPressed: player == null || number == null
              ? null
              : () =>
                  Navigator.of(context).pop(SpecialMove(SpecialCard.outOfOrder, target: player.nickname, bet: number)),
        ),
      ],
    );
  }
}

/// Which card of the hand to transform, and into what.
class _JokerSheet extends StatefulWidget {
  final MatchController match;
  final CardGame? lifted;

  const _JokerSheet({required this.match, required this.lifted});

  @override
  State<_JokerSheet> createState() => _JokerSheetState();
}

class _JokerSheetState extends State<_JokerSheet> {
  late final List<CardGame> _hand = widget.match.me!.handCards;
  late final Seed? _briscola = widget.match.game!.briscola?.seed;

  // The cards on the table, in the order they were played
  late final List<CardGame> _trick = widget.match.game!.playerOrder
      .map((player) => player.playedCard)
      .takeWhile((card) => card != null)
      .nonNulls
      .toList();

  late CardGame _from = widget.lifted ?? _hand.first;
  late Seed _seed = _briscola ?? _trick.firstOrNull?.seed ?? Seed.COINS;
  int _value = 1;

  CardGame get _into => CardGame(_seed, _value, wild: true);

  static const _values = [1, 3, 10, 9, 8, 7, 6, 5, 4, 2];

  String get _outcome {
    final name = cardName(_into);
    if (_trick.isEmpty) return '$name: apri tu la presa.';
    final after = [for (final card in _hand) card == _from ? _into : card];
    if (!GameRules.isValidCard(leadCard: _trick.first, hand: after, card: _into)) {
      return 'Ora non potresti giocarla: hai ancora ${_trick.first.seed.label}.';
    }
    final wins = GameRules.trickWinnerIndex([..._trick, _into], _briscola) == _trick.length;
    return wins ? '$name batte le carte sul tavolo.' : '$name non batte le carte sul tavolo.';
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PaperTitle('Jolly'),
        Flexible(
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(SpecialCard.joker.text),
                const PaperHeading('Quale carta trasformi?'),
                LayoutBuilder(builder: (context, constraints) => _cards(constraints.maxWidth)),
                const PaperHeading('In cosa?'),
                Row(
                  spacing: 7,
                  children: [for (final seed in mascotOrder) Expanded(child: _seedButton(seed))],
                ),
                const SizedBox(height: 10),
                for (final row in [_values.sublist(0, 5), _values.sublist(5)])
                  Padding(
                    padding: const EdgeInsets.only(bottom: 9),
                    child: Row(
                      spacing: 7,
                      children: [for (final value in row) Expanded(child: _valueButton(value))],
                    ),
                  ),
                const SizedBox(height: 2),
                PaperNote(_outcome),
              ],
            ),
          ),
        ),
        const SizedBox(height: 10),
        AppButton(
          label: 'Trasforma',
          color: ButtonColor.green,
          onPressed: () => Navigator.of(context).pop(SpecialMove(SpecialCard.joker, from: _from, into: _into)),
        ),
        const SizedBox(height: 4),
      ],
    );
  }

  Widget _cards(double maxWidth) {
    final width = ((maxWidth - 8 - 4 * 10) / 5).clamp(30.0, 52.0);
    return Padding(
      // Room for the gold frame of the chosen one
      padding: const EdgeInsets.all(6),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: 9,
        runSpacing: 11,
        children: [
          for (final card in _hand)
            Semantics(
              button: true,
              selected: card == _from,
              child: GestureDetector(
                onTap: () => setState(() => _from = card),
                child: PlayingCard(card: card, width: width, border: 2, highlighted: card == _from),
              ),
            ),
        ],
      ),
    );
  }

  Widget _seedButton(Seed seed) => ChunkyButton(
        color: seed == _seed ? ButtonColor.gold : ButtonColor.blue,
        selected: seed == _seed,
        semanticLabel: seed.label,
        onPressed: () => setState(() => _seed = seed),
        child: SuitIcon(seed, size: 28),
      );

  Widget _valueButton(int value) => ChunkyButton(
        color: value == _value ? ButtonColor.gold : ButtonColor.blue,
        height: 46,
        selected: value == _value,
        semanticLabel: cardName(CardGame(_seed, value)),
        onPressed: () => setState(() => _value = value),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: OutlinedText(
            switch (value) { 1 => 'Asso', 8 => 'Fante', 9 => 'Cav.', 10 => 'Re', _ => '$value' },
            size: 15,
            stroke: 4,
          ),
        ),
      );
}
