import 'package:ascensore_client/app.dart';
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
        'gameResult': {'carol': 10, 'dave': 10, 'andrea': -10, 'un_nome_lungo_16': 10}
      });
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
