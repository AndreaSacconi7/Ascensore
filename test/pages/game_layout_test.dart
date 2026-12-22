import 'package:ascensore_client/app.dart';
import 'package:ascensore_client/pages/game/special_cards.dart';
import 'package:ascensore_client/state/app_controller.dart';
import 'package:ascensore_client/state/app_providers.dart';
import 'package:ascensore_client/state/match_controller.dart';
import 'package:ascensore_client/state/pace.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/fonts.dart';
import 'layout_test.dart' show sizes;

Map<String, dynamic> card(String seed, int value) => {'seed': seed, 'value': value};

/// A match against three others, driven by scripted server messages, on every size of screen.
void main() {
  setUpAll(loadAppFonts);

  late FakeConnector connector;
  late AppController app;

  Future<void> send(WidgetTester tester, String type, [Map<String, dynamic> executable = const {}]) async {
    connector.last.receive(type, executable);
    await tester.pump(const Duration(milliseconds: 50));
  }

  // The first of [hands] is over in two bets, so every state of the table can be reached quickly
  Future<void> startMatch(WidgetTester tester, Size size, {double textScale = 1}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    connector = FakeConnector();
    app = AppController(auth: FakeAuthService(token: 'token'), connector: connector.call);
    await tester.pumpWidget(AppProviders(app: app, child: const AscensoreApp()));
    await tester.pump(const Duration(milliseconds: 100));
    await send(tester, 'PLAYER_INFO_RESPONSE',
        {'nickname': 'andrea', 'isLogged': true, 'needsNickname': false, 'inMatch': false});
    app.match.joinGame(players: 4);
    await tester.pump(const Duration(milliseconds: 400));
    await send(tester, 'STARTING_GAME', {
      'connectedPlayers': ['un_nome_lungo_16', 'carol', 'dave', 'andrea'],
      'maxHandSize': 10,
    });
    await send(tester, 'HAND_UPDATE', {
      'cards': [card('COINS', 1)]
    });
    await send(tester, 'BRISCOLA_UPDATE', {'briscolaCard': card('CUPS', 7)});
  }

  Future<void> playFirstHand(WidgetTester tester) async {
    for (final name in ['un_nome_lungo_16', 'carol', 'dave']) {
      await send(tester, 'SETTED_BET', {'nickname': name, 'bet': 0});
    }
    await send(tester, 'PLAYER_STATE_UPDATE',
        {'nickname': 'andrea', 'playerState': 'BET', 'turnMillisLeft': 20000, 'turnMillis': 30000});
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> finishFirstHand(WidgetTester tester) async {
    await send(tester, 'SETTED_BET', {'nickname': 'andrea', 'bet': 0});
    await send(tester, 'PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'WAIT'});
    for (final (i, name) in ['un_nome_lungo_16', 'carol', 'dave', 'andrea'].indexed) {
      await send(tester, 'PLAYED_CARD', {'nickname': name, 'playedCard': card('COINS', i == 3 ? 1 : i + 4)});
    }
    await send(tester, 'END_SET', {
      'nextSetNumber': 2,
      'setsPlayed': 1,
      'nextPlayerOrderAndScore': {'carol': 10, 'dave': 10, 'andrea': -10, 'un_nome_lungo_16': 10},
    });
  }

  Future<void> close(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    app.dispose();
    await tester.pump(const Duration(seconds: 10));
  }

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('a hand fits on $name (${size.width.toInt()}x${size.height.toInt()})', (tester) async {
      await startMatch(tester, size);
      expect(tester.takeException(), isNull, reason: 'riding to the first floor');
      await playFirstHand(tester);
      expect(find.text('Quante prese farai?'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'betting');
      await finishFirstHand(tester);
      expect(tester.takeException(), isNull, reason: 'the last trick');
      await tester.pump(Pace.lastTrick);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Bloccato tra i piani'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'results');
      await send(tester, 'END_GAME', {
        'gameResult': {'carol': 10, 'dave': 10, 'un_nome_lungo_16': 10, 'andrea': -10}
      });
      await tester.pump(Pace.setResult);
      await tester.pump(const Duration(seconds: 1));
      expect(find.textContaining('I premi arrivano'), findsOneWidget);
      await send(tester, 'MATCH_REWARDS', {'trophies': 40, 'coins': 340, 'load': 'suitcase', 'liftFull': false});
      expect(find.text('+340'), findsOneWidget);
      expect(tester.takeException(), isNull, reason: 'the rewards');
      await close(tester);
    });
  }

  for (final MapEntry(key: name, value: size) in sizes.entries) {
    testWidgets('the special cards fit on $name', (tester) async {
      await startMatch(tester, size);
      void fits(String what) => expect(tester.takeException(), isNull, reason: what);
      Future<void> tap(Finder finder) async {
        await tester.ensureVisible(finder.last);
        await tester.tap(finder.last);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      Future<void> specials(Map<String, int> waits) async {
        await send(tester, 'SPECIAL_CARDS_UPDATE', {
          'cards': [
            for (final MapEntry(key: card, value: wait) in waits.entries) {'card': card, 'wait': wait},
          ],
          'charged': {'un_nome_lungo_16': 2, 'carol': 1, 'dave': 0, 'andrea': 2},
          'counts': {'un_nome_lungo_16': 2, 'carol': 2, 'dave': 2, 'andrea': 2},
        });
      }

      // The tenth hand, with the most cards to choose from
      await send(tester, 'INFO_AFTER_RECONNECTION', {
        'set': 10,
        'round': 0,
        'setsPlayed': 9,
        'maxHandSize': 10,
        'scores': {'andrea': -110},
        'bets': <String, int>{},
        'roundsWon': <String, int>{},
        'playedCards': <String, dynamic>{},
      });
      await send(tester, 'HAND_UPDATE', {
        'cards': [
          for (var value = 1; value <= 9; value++) card('CUPS', value),
          {...card('COINS', 1), 'wild': true},
        ],
      });
      await specials({'swap': 0, 'joker': 0});
      await send(tester, 'PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'SPECIAL'});
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('Prima delle scommesse'), findsOneWidget);
      fits('before the bets');
      final buttons = find.byType(SpecialButton);
      await tap(buttons.first);
      expect(find.text('Con chi?'), findsOneWidget);
      fits('choosing an opponent');
      await tester.pump(const Duration(seconds: 20));
      expect(find.text('Con chi?'), findsOneWidget, reason: 'the clock waits while a card is being read');
      await tap(find.byTooltip('Chiudi'));

      await specials({'outOfOrder': 0, 'joker': 0});
      await send(tester, 'PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'BET'});
      await tap(buttons.first);
      expect(find.text('Quale numero?'), findsOneWidget);
      fits('forbidding a number');
      await send(tester, 'PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'WAIT'});
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Quale numero?'), findsNothing, reason: 'the time is up: the match goes on without the card');
      await send(tester, 'PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'BET'});
      await send(tester, 'SPECIAL_CARD_USED',
          {'nickname': 'un_nome_lungo_16', 'card': 'outOfOrder', 'target': 'andrea', 'bet': 3});
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Non puoi dire 3'), findsWidgets);
      fits('announcing a card');
      await tester.pump(Pace.special);
      expect(find.text('10 e 3 sono fuori servizio'), findsOneWidget, reason: 'the last to bet has one already');
      fits('betting with two numbers forbidden');

      await send(tester, 'PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'PUT'});
      await tap(buttons.last);
      expect(find.text('Quale carta trasformi?'), findsOneWidget);
      fits('the joker');
      await tap(find.text('Trasforma'));
      expect(find.text('Quale carta trasformi?'), findsNothing);
      expect(connector.last.sentTypes, contains('USE_SPECIAL_CARD'));

      await send(tester, 'SHOWN_HAND', {
        'nickname': 'carol',
        'cards': [for (var value = 1; value <= 10; value++) card('SWORDS', value)],
      });
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('Le carte di carol'), findsOneWidget);
      fits('the peephole');
      await tester.pump(Pace.shownHand);
      await tester.pump();
      expect(find.text('Le carte di carol'), findsNothing);

      await send(tester, 'SPECIAL_CARD_USED', {'nickname': 'andrea', 'card': 'joker'});
      await tester.pump(Pace.special);
      await specials({'outOfOrder': 0, 'joker': 4});
      await finishFirstHand(tester);
      await tester.pump(Pace.lastTrick);
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Ancora 4'), findsOneWidget);
      fits('results with a card recharging');
      await close(tester);
    });
  }

  testWidgets('a hand fits with large text on a small phone', (tester) async {
    await startMatch(tester, const Size(375, 667), textScale: 1.3);
    await playFirstHand(tester);
    await finishFirstHand(tester);
    await tester.pump(Pace.lastTrick);
    await tester.pump(const Duration(milliseconds: 500));
    expect(tester.takeException(), isNull);
    await close(tester);
  });

  testWidgets('the whole bet panel can be used on the smallest phone', (tester) async {
    await startMatch(tester, const Size(320, 568));
    await playFirstHand(tester);
    // The last to bet, with nobody betting a trick, may not say 1
    await tester.tap(find.text('1').last, warnIfMissed: false);
    await tester.pump();
    expect(find.text('Conferma 1'), findsNothing);
    await tester.tap(find.text('0').last);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(find.text('Conferma 0').last);
    await tester.pump();
    expect(connector.last.sentTypes, contains('SET_BET'));
    await close(tester);
  });

  testWidgets('the doors wait for the results to be read, or for the button', (tester) async {
    await startMatch(tester, const Size(393, 852));
    await playFirstHand(tester);
    await finishFirstHand(tester);
    expect(find.text('Sali al 2'), findsNothing, reason: 'the last trick first');
    await tester.pump(Pace.lastTrick);
    await tester.pump(const Duration(milliseconds: 500));
    expect(app.match.game!.playerNamed('andrea')!.roundsWon, 1, reason: 'the last trick counts too');

    await tester.tap(find.text('Sali al 2').last);
    await tester.pump(const Duration(milliseconds: 300));
    expect(app.match.lastSetResult.name, 'none');
    expect(find.text('Si sale'), findsOneWidget);
    await tester.pump(Pace.ride(toTop: false));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('Si sale'), findsNothing, reason: 'arrived: the doors are open');
    expect(app.match.phase, MatchPhase.playing);
    await close(tester);
  });
}
