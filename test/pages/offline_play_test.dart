import 'package:ascensore_client/app.dart';
import 'package:ascensore_client/model/player_state.dart';
import 'package:ascensore_client/pages/game/hand_fan.dart';
import 'package:ascensore_client/state/app_controller.dart';
import 'package:ascensore_client/state/app_providers.dart';
import 'package:ascensore_client/state/match_controller.dart';
import 'package:ascensore_client/ui/game_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/fonts.dart';

/// All 19 hands against three bots, only by touching the screen.
void main() {
  setUpAll(loadAppFonts);

  testWidgets('a whole match can be played from the home to the final standing', (tester) async {
    tester.view.physicalSize = const Size(393, 852);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final app = AppController(auth: FakeAuthService(), connector: FakeConnector().call);
    await tester.pumpWidget(AppProviders(app: app, child: const AscensoreApp()));
    await tester.pump(const Duration(milliseconds: 500));
    // The labels are drawn twice, for their outline
    await tester.tap(find.text('4').last);
    await tester.pump();
    await tester.tap(find.text('GIOCA').last);
    await tester.pump(const Duration(milliseconds: 500));

    final match = app.match;
    var bets = 0, cards = 0, results = 0;
    for (var step = 0; step < 6000 && match.phase != MatchPhase.over; step++) {
      await tester.pump(const Duration(milliseconds: 250));
      final me = match.me;
      if (me == null) continue;
      final up = find.textContaining(RegExp(r'^(Sali|Scendi) al \d+$'));
      if (up.evaluate().isNotEmpty) {
        await tester.tap(up.last, warnIfMissed: false);
        results++;
      } else if (me.playerState == PlayerState.BET &&
          find.text('Quante prese farai?').hitTestable().evaluate().isNotEmpty) {
        for (final bet in ['0', '1']) {
          // Nothing happens if it is out of order, with its tape over the number
          await tester.tap(find.text(bet).last, warnIfMissed: false);
          await tester.pump(const Duration(milliseconds: 50));
          if (find.text('Conferma $bet').evaluate().isNotEmpty) break;
        }
        await tester.tap(find.textContaining('Conferma').last);
        await tester.pump(const Duration(milliseconds: 50));
        if (me.hasBet) bets++;
      } else if (me.playerState == PlayerState.PUT) {
        final hand = find.descendant(of: find.byType(HandFan), matching: find.byType(PlayingCard));
        for (var i = 0; i < me.handCards.length; i++) {
          final before = me.handCards.length;
          // Only the left edge of a card is free of the next one
          final spot = tester.getTopLeft(hand.at(i)) + const Offset(9, 60);
          await tester.tapAt(spot);
          await tester.pump(const Duration(milliseconds: 200));
          await tester.tapAt(spot);
          await tester.pump(const Duration(milliseconds: 50));
          if (me.playerState != PlayerState.PUT || me.handCards.length < before) {
            cards++;
            break;
          }
        }
      }
    }
    expect(tester.takeException(), isNull);
    expect(match.phase, MatchPhase.over);
    expect((bets, cards), (19, 100), reason: '19 hands, from 1 to 10 cards and back');
    expect(results, greaterThanOrEqualTo(18));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Gioca ancora'), findsWidgets);

    await tester.pumpWidget(const SizedBox());
    app.dispose();
    await tester.pump(const Duration(seconds: 10));
  });
}
