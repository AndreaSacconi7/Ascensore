import 'dart:math';

import '../model/card_game.dart';
import '../model/game_rules.dart';
import '../model/seed.dart';
import '../model/special_card.dart';
import '../model/special_rules.dart';

/// Decisions of a computer opponent: a simple, readable strategy rather than a perfect one.
///
/// Betting estimates how many tricks the hand is likely to take. Playing tries to make exactly the bet:
/// win cheaply while tricks are still needed, otherwise get rid of strong cards without taking the trick.
class BotBrain {
  BotBrain([Random? random]) : _random = random ?? Random();

  final Random _random;

  /// How many tricks to bet with [hand]: the number closest to the estimate that is not [forbidden].
  int chooseBet({
    required List<CardGame> hand,
    required Seed? briscola,
    required int players,
    Set<int> forbidden = const {},
  }) {
    final expected = _expectedTricks(hand, briscola, players);
    final allowed = [
      for (var bet = 0; bet <= hand.length; bet++)
        if (!forbidden.contains(bet)) bet,
    ];
    return allowed.reduce((best, bet) => (bet - expected).abs() < (best - expected).abs() ? bet : best);
  }

  /// The card to play from [hand], following the lead seed when required (not when [free] to play any).
  CardGame chooseCard({
    required List<CardGame> hand,
    required List<CardGame> trick,
    required Seed? briscola,
    required int tricksNeeded,
    bool free = false,
  }) {
    final lead = trick.isEmpty ? null : trick.first;
    final valid = hand.where((c) => free || GameRules.isValidCard(leadCard: lead, hand: hand, card: c)).toList();
    final wantsTrick = tricksNeeded > 0;
    // In the peak set the first card of the trick becomes the briscola
    final trump = briscola ?? lead?.seed;

    if (trick.isEmpty) {
      final byPower = List.of(valid)..sort((a, b) => _power(a, trump).compareTo(_power(b, trump)));
      return wantsTrick ? byPower.last : byPower.first;
    }

    final winning = valid.where((c) => _wouldWin(c, trick, trump)).toList()
      ..sort((a, b) => _power(a, trump).compareTo(_power(b, trump)));
    final losing = valid.where((c) => !_wouldWin(c, trick, trump)).toList()
      ..sort((a, b) => _power(a, trump).compareTo(_power(b, trump)));

    if (wantsTrick) {
      // Win as cheaply as possible, or throw away the weakest card
      return winning.isNotEmpty ? winning.first : losing.first;
    }
    // Get rid of the strongest card that still loses, or win with the weakest if there is no choice
    return losing.isNotEmpty ? losing.last : winning.first;
  }

  ///// Special cards: which of the [usable] ones to use now, if any /////

  /// What bots may bring to a match. The other cards only help a human eye.
  static const specials = [
    SpecialCard.doubleRide,
    SpecialCard.swap,
    SpecialCard.afterYou,
    SpecialCard.joker,
    SpecialCard.brake,
    SpecialCard.outOfOrder,
    SpecialCard.stairs,
    SpecialCard.newBriscola,
  ];

  /// Before the bets: get rid of a poor hand, or of a briscola it has no card of.
  SpecialMove? beforeBets({
    required Set<SpecialCard> usable,
    required List<CardGame> hand,
    required Seed? briscola,
    required List<String> opponents,
  }) {
    if (usable.isEmpty) return null;
    final players = opponents.length + 1;
    final poor = _expectedTricks(hand, briscola, players) < hand.length / players * 0.6;
    if (usable.contains(SpecialCard.swap) && hand.length >= 3 && poor && _chance(0.5)) {
      return SpecialMove(SpecialCard.swap, target: _any(opponents));
    }
    final noBriscola = hand.every((card) => card.seed != briscola);
    if (usable.contains(SpecialCard.newBriscola) && hand.length >= 2 && noBriscola && _chance(0.4)) {
      return const SpecialMove(SpecialCard.newBriscola);
    }
    return null;
  }

  /// On its turn to bet: double when the estimate is close to a whole number, play safe when it is not, or take the
  /// likeliest number from an opponent who has [yetToBet].
  SpecialMove? whileBetting({
    required Set<SpecialCard> usable,
    required List<CardGame> hand,
    required Seed? briscola,
    required int players,
    required List<String> yetToBet,
  }) {
    if (usable.isEmpty) return null;
    final expected = _expectedTricks(hand, briscola, players);
    final doubt = (expected - expected.round()).abs();
    if (usable.contains(SpecialCard.doubleRide) && hand.length >= 3 && doubt < 0.2 && _chance(0.45)) {
      return const SpecialMove(SpecialCard.doubleRide);
    }
    if (usable.contains(SpecialCard.brake) && hand.length >= 4 && doubt > 0.3 && _chance(0.6)) {
      return const SpecialMove(SpecialCard.brake);
    }
    if (usable.contains(SpecialCard.outOfOrder) && yetToBet.isNotEmpty && _chance(0.35)) {
      return SpecialMove(SpecialCard.outOfOrder, target: _any(yetToBet), bet: (hand.length / players).round());
    }
    return null;
  }

  /// On its turn to play: ignore the lead seed, or make up a card, when nothing else serves the bet.
  SpecialMove? whilePlaying({
    required Set<SpecialCard> usable,
    required List<CardGame> hand,
    required List<CardGame> trick,
    required Seed? briscola,
    required int tricksNeeded,
  }) {
    if (usable.isEmpty || trick.isEmpty) return null;
    final lead = trick.first;
    final trump = briscola ?? lead.seed;
    bool wins(CardGame card) => _wouldWin(card, trick, trump);
    final valid = hand.where((card) => GameRules.isValidCard(leadCard: lead, hand: hand, card: card)).toList();
    final blocked = hand.where((card) => !valid.contains(card)).toList();
    if (usable.contains(SpecialCard.stairs)) {
      final helps = tricksNeeded > 0
          ? !valid.any(wins) && blocked.any(wins)
          : valid.every(wins) && blocked.any((card) => !wins(card));
      if (helps) return const SpecialMove(SpecialCard.stairs);
    }
    // Only when it needs nearly all the tricks left
    final urgent = tricksNeeded > 0 && tricksNeeded >= hand.length - 1;
    if (usable.contains(SpecialCard.joker) && urgent && !valid.any(wins)) {
      final weakestFirst = List.of(hand)..sort((a, b) => GameRules.strength(a).compareTo(GameRules.strength(b)));
      for (final from in weakestFirst) {
        for (final seed in {trump, lead.seed}) {
          final ace = CardGame(seed, 1, wild: true);
          final after = [for (final card in hand) card == from ? ace : card];
          if (GameRules.isValidCard(leadCard: lead, hand: after, card: ace) && wins(ace)) {
            return SpecialMove(SpecialCard.joker, from: from, into: ace);
          }
        }
      }
    }
    return null;
  }

  bool _chance(double probability) => _random.nextDouble() < probability;

  T _any<T>(List<T> values) => values[_random.nextInt(values.length)];

  double _expectedTricks(List<CardGame> hand, Seed? briscola, int players) =>
      hand.fold<double>(0, (sum, card) => sum + _winChance(card, briscola, players));

  bool _wouldWin(CardGame card, List<CardGame> trick, Seed? trump) {
    final all = [...trick, card];
    return GameRules.trickWinnerIndex(all, trump) == all.length - 1;
  }

  // Rough overall strength: any briscola beats any other seed
  int _power(CardGame card, Seed? trump) => GameRules.strength(card) + (card.seed == trump ? 20 : 0);

  // Chance that this card takes a trick, from its rank and whether it is briscola
  double _winChance(CardGame card, Seed? briscola, int players) {
    final strength = GameRules.strength(card); // 2..12, ace = 12
    final crowd = 2 / players; // more opponents, fewer tricks for each card
    if (briscola == null) {
      // Peak set: whoever leads chooses the briscola
      return strength >= 11 ? 0.55 * crowd + _jitter() : 0.05;
    }
    if (card.seed == briscola) {
      return (0.35 + 0.05 * strength).clamp(0.0, 0.95) * (0.85 + 0.15 * crowd);
    }
    if (strength == 12) return 0.7 * crowd + _jitter();
    if (strength == 11) return 0.45 * crowd;
    if (strength >= 9) return 0.15 * crowd;
    return 0.02;
  }

  // A little variety, so bots do not all bet the same with similar hands
  double _jitter() => (_random.nextDouble() - 0.5) * 0.1;
}
