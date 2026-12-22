import 'package:ascensore_client/model/card_game.dart';
import 'package:ascensore_client/model/game_rules.dart';
import 'package:ascensore_client/model/seed.dart';
import 'package:ascensore_client/model/special_card.dart';
import 'package:ascensore_client/model/special_rules.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  String? whyNot(
    SpecialCard card, {
    SpecialMoment? moment = SpecialMoment.betting,
    int wait = 0,
    bool usedInHand = false,
    int handSize = 5,
    bool isPeakSet = false,
    bool isFirstTrick = true,
    bool canBan = true,
    bool mustFollow = true,
  }) =>
      SpecialRules.whyNot(
        HeldSpecial(card, wait: wait),
        moment: moment,
        usedInHand: usedInHand,
        handSize: handSize,
        isPeakSet: isPeakSet,
        isFirstTrick: isFirstTrick,
        canBan: canBan,
        mustFollow: mustFollow,
      );

  Set<SpecialCard> usableIn(SpecialMoment? moment) =>
      SpecialCard.values.where((card) => whyNot(card, moment: moment) == null).toSet();

  test('every card has its moment', () {
    const early = {SpecialCard.doubleRide, SpecialCard.brake, SpecialCard.peephole, SpecialCard.outOfOrder};
    expect(usableIn(SpecialMoment.beforeBets), {...early, SpecialCard.swap, SpecialCard.newBriscola});
    expect(usableIn(SpecialMoment.betting), early);
    expect(usableIn(SpecialMoment.playing), {SpecialCard.joker, SpecialCard.floorChange, SpecialCard.stairs});
    expect(usableIn(SpecialMoment.trickWon), {SpecialCard.afterYou});
    expect(usableIn(null), isEmpty, reason: 'someone else is on turn');
  });

  test('some moments are not enough', () {
    expect(whyNot(SpecialCard.newBriscola, moment: SpecialMoment.beforeBets, isPeakSet: true), isNotNull);
    expect(whyNot(SpecialCard.outOfOrder, handSize: 1), isNotNull);
    expect(whyNot(SpecialCard.outOfOrder, canBan: false), isNotNull);
    expect(whyNot(SpecialCard.floorChange, moment: SpecialMoment.playing, isFirstTrick: false), isNotNull);
    expect(whyNot(SpecialCard.stairs, moment: SpecialMoment.playing, mustFollow: false), isNotNull);
  });

  test('one card per hand, and only when it is charged', () {
    expect(whyNot(SpecialCard.brake, usedInHand: true), contains('Una sola carta speciale per mano'));
    expect(whyNot(SpecialCard.brake, wait: 3), contains('mancano 3 piani'));
    expect(whyNot(SpecialCard.brake, wait: 1), contains('manca 1 piano'));
  });

  test('double points count both ways, the brake only saves from losing', () {
    expect(SpecialRules.setScore(2, 2, SpecialCard.doubleRide), 60);
    expect(SpecialRules.setScore(2, 0, SpecialCard.doubleRide), -40);
    expect(SpecialRules.setScore(2, 0, SpecialCard.brake), 0);
    expect(SpecialRules.setScore(2, 2, SpecialCard.brake), 30);
    expect(SpecialRules.setScore(2, 0, null), -20);
  });

  test('of two equal cards, one made by a joker, the first played wins', () {
    const real = CardGame(Seed.CUPS, 1), made = CardGame(Seed.CUPS, 1, wild: true);
    expect(real, isNot(made), reason: 'both can be in the same hand');
    expect(GameRules.trickWinnerIndex(const [real, made], null), 0);
    expect(GameRules.trickWinnerIndex(const [made, real], null), 0);
    expect(CardGame.fromJson(made.toJson()), made);
    expect(real.toJson(), {'seed': 'CUPS', 'value': 1}, reason: 'the server knows nothing about jokers');
  });

  test('the runner-up is the best of the others, by the same lead seed', () {
    const trick = [CardGame(Seed.CUPS, 2), CardGame(Seed.CUPS, 9), CardGame(Seed.COINS, 1), CardGame(Seed.SWORDS, 2)];
    expect(GameRules.trickWinnerIndex(trick, Seed.SWORDS), 3);
    expect(GameRules.trickWinnerIndex(trick, Seed.SWORDS, except: 3), 1);
    expect(GameRules.trickWinnerIndex(const [CardGame(Seed.CUPS, 2), CardGame(Seed.COINS, 1)], null, except: 0), 1);
  });
}
