import 'dart:math';

import 'package:ascensore_client/app_screen_state.dart';
import 'package:ascensore_client/model/card_game.dart';
import 'package:ascensore_client/model/game_rules.dart';
import 'package:ascensore_client/model/player_state.dart';
import 'package:ascensore_client/model/seed.dart';
import 'package:ascensore_client/model/set_result_animation_state.dart';
import 'package:ascensore_client/model/special_card.dart';
import 'package:ascensore_client/model/special_rules.dart';
import 'package:ascensore_client/state/app_controller.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';

/// Plays whole matches in the mode with special cards through the client, using them whenever it can.
void main() {
  late AppController app;
  late Random random;
  late List<SpecialCard> used;

  T any<T>(List<T> values) => values[random.nextInt(values.length)];

  // A complete move with [card], as the sheets of the table build it
  SpecialMove moveWith(SpecialCard card) {
    final game = app.match.game!, me = app.match.me!;
    final opponents = game.players.where((p) => p != me).map((p) => p.nickname).toList();
    return switch (card) {
      SpecialCard.swap || SpecialCard.peephole => SpecialMove(card, target: any(opponents)),
      SpecialCard.outOfOrder => SpecialMove(
          card,
          target: any(app.match.bannableOpponents).nickname,
          bet: random.nextInt(game.set + 1),
        ),
      SpecialCard.floorChange => SpecialMove(card, bet: me.bet == 0 ? 1 : me.bet - 1),
      SpecialCard.joker => SpecialMove(
          card,
          from: any(me.handCards),
          into: CardGame(any(Seed.values), 1 + random.nextInt(10), wild: true),
        ),
      _ => SpecialMove(card),
    };
  }

  void playStep() {
    final match = app.match, game = match.game!, me = match.me!;
    if (match.shownHand != null) match.closeShownHand();
    final moment = SpecialRules.momentOf(me.playerState);
    if (moment == null || match.specialInUse != null) return;
    final usable = me.specials.where((held) => match.whyNotSpecial(held) == null).toList();
    if (usable.isNotEmpty) {
      final card = any(usable).card;
      used.add(card);
      match.useSpecialCard(moveWith(card));
      return;
    }
    switch (me.playerState) {
      case PlayerState.BET:
        final forbidden = {
          GameRules.forbiddenBet(playerOrder: game.playerOrder, myNickname: me.nickname, cardsInHand: game.set),
          me.bannedBet,
        };
        match.setBet([for (var bet = 0; bet <= game.set; bet++) bet].firstWhere((bet) => !forbidden.contains(bet)));
      case PlayerState.PUT:
        final free = game.freePlayer == me;
        match.putCard(any([
          for (final card in me.handCards)
            if (free || GameRules.isValidCard(leadCard: match.leadCard, hand: me.handCards, card: card)) card,
        ]));
      default:
        match.passSpecialCard();
    }
  }

  void run(int seed, void Function(FakeAsync async) body) => fakeAsync((async) {
        random = Random(seed);
        used = [];
        app = AppController(auth: FakeAuthService(), connector: FakeConnector().call);
        body(async);
      });

  void playToTheEnd(FakeAsync async, {void Function()? onResult}) {
    var shown = 0;
    for (var step = 0; step < 40000 && app.screen != AppScreenState.gameOver; step++) {
      async.elapse(const Duration(milliseconds: 300));
      expect(app.match.consumeNotice(), isNull, reason: 'the match never refuses what the client allows');
      if (app.match.game == null) continue;
      if (app.match.lastSetResult != SetResultAnimationState.none && shown != app.match.game!.setNumber) {
        shown = app.match.game!.setNumber;
        onResult?.call();
      }
      if (app.screen != AppScreenState.gameOver) playStep();
      async.elapse(const Duration(milliseconds: 50));
    }
  }

  const decks = [
    [SpecialCard.doubleRide, SpecialCard.joker],
    [SpecialCard.swap, SpecialCard.stairs],
    [SpecialCard.afterYou, SpecialCard.brake],
    [SpecialCard.peephole, SpecialCard.floorChange],
    [SpecialCard.outOfOrder, SpecialCard.newBriscola],
  ];
  for (final (i, deck) in decks.indexed) {
    for (final bots in [1, 2, 3]) {
      test('a whole match with ${deck.map((card) => card.label).join(' and ')} against $bots', () {
        run(10 * i + bots, (async) {
          app.match.playOffline(bots: bots, deck: deck);
          async.flushMicrotasks();
          expect(app.match.game!.specialCards, isTrue);
          expect(app.match.game!.players.map((p) => p.specialsCharged), everyElement(2));

          var results = 0;
          playToTheEnd(async, onResult: () {
            results++;
            final game = app.match.game!;
            // By now the match is already on the next set
            expect(
              game.players.fold<int>(0, (sum, p) => sum + p.roundsWon),
              GameRules.handSize(game.setsPlayed - 1, game.maxHandSize),
              reason: 'every trick has a winner',
            );
            for (final player in game.players) {
              expect(
                app.match.lastSetDeltas[player.nickname],
                SpecialRules.setScore(player.bet, player.roundsWon, player.effect),
                reason: 'set ${game.setsPlayed}: the table shows what the points are made of',
              );
            }
          });

          expect(app.screen, AppScreenState.gameOver);
          expect(app.match.game!.setNumber, 19);
          expect(results, 18, reason: 'the last set goes straight to the final standing');
          expect(used.toSet(), deck.toSet(), reason: 'both cards had their moment');
          expect(app.progress.trophies, 0, reason: 'offline there is nothing to win');
          expect(app.progress.coins, 0);
          expect(app.match.rewards, isNull);
        });
      });
    }
  }

  test('a card recharges a floor per hand, two with an exact bet, and all are ready at the top', () {
    run(7, (async) {
      app.match.playOffline(bots: 1, deck: const [SpecialCard.doubleRide, SpecialCard.brake]);
      async.flushMicrotasks();
      final waits = <int, int>{};
      playToTheEnd(async, onResult: () {
        final game = app.match.game!, me = app.match.me!;
        for (final held in me.specials) {
          if (held.waitBefore > 0) {
            final exact = me.bet == me.roundsWon;
            final toTop = game.isPeakSet;
            expect(held.wait, toTop ? 0 : max(0, held.waitBefore - (exact ? 2 : 1)));
          }
        }
        waits[game.setsPlayed] = me.specials.where((held) => !held.isCharged).length;
      });
      expect(waits[1], 1, reason: 'one was used in the first hand');
      expect(waits[9], 0, reason: 'the tenth hand is the top floor');
    });
  });

  test('without a deck the match is the classic one', () {
    run(3, (async) {
      app.match.playOffline(bots: 3);
      playToTheEnd(async);
      expect(app.screen, AppScreenState.gameOver);
      expect(app.match.game!.specialCards, isFalse);
      expect(app.match.me!.specials, isEmpty);
      expect(app.match.game!.players.map((p) => p.specialCount), everyElement(0));
    });
  });

  test('without special cards of your own the bots still have theirs', () {
    run(4, (async) {
      app.match.playOffline(bots: 2, deck: const []);
      async.flushMicrotasks();
      expect(app.match.me!.specials, isEmpty);
      expect(app.match.game!.players.where((p) => p.isBot).map((p) => p.specialsCharged), everyElement(2));
      playToTheEnd(async);
      expect(app.screen, AppScreenState.gameOver);
    });
  });
}
