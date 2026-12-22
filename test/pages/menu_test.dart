import 'package:ascensore_client/app.dart';
import 'package:ascensore_client/model/load.dart';
import 'package:ascensore_client/model/special_card.dart';
import 'package:ascensore_client/pages/menu/goods_lift.dart';
import 'package:ascensore_client/state/app_controller.dart';
import 'package:ascensore_client/state/app_providers.dart';
import 'package:ascensore_client/state/progress.dart';
import 'package:ascensore_client/state/settings.dart';
import 'package:ascensore_client/ui/special_card_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/fakes.dart';
import '../support/fonts.dart';
import 'layout_test.dart' show sizes;

/// The pages of the menu, for a player who has already won something, with a server that answers.
void main() {
  setUpAll(loadAppFonts);

  late DateTime now;
  late FakeAccount account;
  late FakeConnector connector;
  late Progress progress;
  late Settings settings;
  late AppController app;

  Future<void> show(WidgetTester tester, Size size, {int wins = 3, double textScale = 1, bool online = true}) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    now = DateTime(2026, 5, 4, 10);
    account = FakeAccount(now: () => now, trophies: 40 * wins, coins: 50 * wins);
    for (var i = 0; i < wins; i++) {
      account.addLoad(LoadKind.values[i % 3]);
    }
    progress = Progress(now: () => now);
    settings = Settings()..specialCards = true;
    connector = FakeConnector(account);
    app = AppController(
      auth: FakeAuthService(token: online ? 'token' : null),
      connector: connector.call,
      progress: progress,
    );
    await tester.pumpWidget(AppProviders(app: app, settings: settings, child: const AscensoreApp()));
    await tester.pump(const Duration(milliseconds: 100));
    if (online) connector.last.login('andrea');
    await tester.pump(const Duration(seconds: 1));
  }

  // The outlined labels are drawn twice
  Future<void> tap(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder.last);
    await tester.tap(finder.last);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
  }

  // Stops the heartbeat of the connection too
  Future<void> end(WidgetTester tester) async {
    await tester.pumpWidget(const SizedBox());
    app.dispose();
    await tester.pump(const Duration(seconds: 10));
  }

  Future<void> close(WidgetTester tester) => tap(tester, find.byTooltip('Chiudi'));

  for (final MapEntry(key: name, value: size) in {
    ...sizes,
    'iPhone SE with large text': const Size(375, 667),
  }.entries) {
    testWidgets('every page and sheet fits on $name', (tester) async {
      final textScale = name.contains('large text') ? 1.3 : 1.0;
      await show(tester, size, textScale: textScale);
      void fits(String what) => expect(tester.takeException(), isNull, reason: what);
      fits('home');

      await tap(tester, find.text('Modalità'));
      expect(find.text('Classica'), findsWidgets);
      fits('modes');
      await close(tester);

      await tap(tester, find.byType(GoodsLift));
      expect(find.text('Cosa può uscire'), findsOneWidget);
      fits('loads, none on the lift');
      await tap(tester, find.text('Fai salire').first);
      expect(progress.climbing, isNotNull);
      await tap(tester, find.byType(GoodsLift));
      expect(find.textContaining('Arriva tra'), findsOneWidget);
      fits('loads, one climbing');
      await close(tester);

      await tap(tester, find.text('Shop'));
      expect(find.text('Portineria'), findsOneWidget);
      fits('shop');
      await tap(tester, find.byType(SpecialCardView).first);
      expect(find.text('Come sbloccarla'), findsOneWidget);
      fits('a card to unlock');
      await close(tester);

      await tap(tester, find.text('Collezione'));
      expect(find.text('Il tuo mazzo'), findsOneWidget);
      fits('collection');
      await tap(tester, find.byType(SpecialCardView).first);
      fits('a card of the deck');
      await tap(tester, find.text('Togli dal mazzo'));
      expect(find.text('Posto libero'), findsOneWidget);
      fits('collection with a free place');

      await tap(tester, find.text('Home'));
      await tap(tester, find.text('120'));
      expect(find.text('Il palazzo'), findsOneWidget);
      fits('the building');
      await tap(tester, find.byTooltip('Classifica'));
      connector.last.receive('LEADERBOARD', {
        'players': [
          for (var place = 1; place <= 50; place++)
            {'place': place, 'nickname': 'un_nome_lungo_$place', 'trophies': 5000 - place},
        ],
        'place': 12345,
        'trophies': 120,
      });
      await tester.pump(const Duration(milliseconds: 100));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('un_nome_lungo_50'), findsOneWidget);
      expect(find.text('12345°'), findsOneWidget, reason: 'the player, after the best ones');
      fits('the leaderboard');
      await end(tester);
    });
  }

  testWidgets('a load that reaches the top opens on its cards', (tester) async {
    await show(tester, const Size(393, 852), wins: 1);
    final cards = progress.owned.length, coins = progress.coins;
    await tap(tester, find.byType(GoodsLift));
    await tap(tester, find.text('Fai salire'));
    expect(connector.last.sentTypes.last, 'SEND_UP_LOAD');
    expect(find.text('Apri!'), findsNothing);
    now = now.add(const Duration(hours: 10));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Apri!'), findsOneWidget);

    await tap(tester, find.byType(GoodsLift));
    expect(find.text('Din don!'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Nuova!'), findsWidgets);
    expect(tester.takeException(), isNull);
    expect(progress.owned.length, greaterThan(cards));
    expect(progress.coins, greaterThan(coins));

    await tap(tester, find.text('Continua'));
    expect(find.text('GIOCA'), findsWidgets);
    expect(find.text('vuoto'), findsOneWidget);
    await end(tester);
  });

  testWidgets('a floor gives its gift, and says when the load does not fit', (tester) async {
    await show(tester, const Size(393, 852));
    await tap(tester, find.text('120'));
    final claims = find.text('Ritira');
    // Each label is drawn twice; from the top: the fourth floor, the third, the second
    expect(claims, findsNWidgets(6));
    await tap(tester, claims.at(2));
    expect(find.text('Montacarichi pieno: apri prima un carico'), findsOneWidget);
    final coins = progress.coins;
    await tap(tester, claims.at(4));
    expect(progress.coins, coins + palaceFloors[1].coins);
    await tap(tester, claims.first);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Piano 4'), findsWidgets);
    expect(progress.owned, contains(SpecialCard.floorChange));
    await end(tester);
  });

  testWidgets('the mode is the same online and offline', (tester) async {
    await show(tester, const Size(393, 852));
    await tap(tester, find.text('Online'));
    expect(find.text('Speciale'), findsWidgets);
    await tap(tester, find.text('GIOCA'));
    expect(connector.last.sent.last, {
      'commandType': 'JOIN_GAME_REQUEST',
      'executable': {
        'players': settings.players,
        'mode': 'SPECIAL',
        'specialCards': ['doubleRide', 'brake'],
      },
    });
    app.match.leaveGame();
    await tester.pump(const Duration(milliseconds: 500));

    await tap(tester, find.text('Modalità'));
    await tap(tester, find.text('Classica'));
    expect(settings.specialCards, isFalse);
    await tap(tester, find.text('GIOCA'));
    expect(connector.last.sent.last['executable'], {'players': settings.players, 'mode': 'CLASSIC'});
    await end(tester);
  });

  testWidgets('a player the server has never met goes online from the shop', (tester) async {
    await show(tester, const Size(320, 568), wins: 0, online: false);
    await tap(tester, find.text('Shop'));
    expect(tester.takeException(), isNull);
    expect(find.byType(SpecialCardView), findsNothing);
    await tap(tester, find.text('100'));
    expect(find.textContaining('Il server non risponde'), findsOneWidget);
    await tap(tester, find.text('Vai online'));
    connector.last.login('andrea');
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Vai online'), findsNothing);
    expect(find.byType(SpecialCardView), findsNWidgets(3));
    await end(tester);
  });

  testWidgets('a card bought in the shop is delivered', (tester) async {
    await show(tester, const Size(393, 852));
    account.coins = 1000;
    connector.last.receive('PROGRESS_UPDATE', account.state());
    await tester.pump(const Duration(milliseconds: 100));
    await tap(tester, find.text('Shop'));
    await tap(tester, find.text('${SpecialCard.joker.rarity.price}'));
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Consegnata!'), findsWidgets);
    expect(progress.owned, contains(SpecialCard.joker));
    await end(tester);
  });

  testWidgets('the shop says how many coins are missing', (tester) async {
    await show(tester, const Size(393, 852), wins: 0);
    await tap(tester, find.text('Shop'));
    await tap(tester, find.text('100'));
    expect(find.text('Ti mancano 100 denari'), findsOneWidget);
    await end(tester);
  });
}
