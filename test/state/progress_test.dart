import 'dart:async';

import 'package:ascensore_client/message/leaderboard.dart';
import 'package:ascensore_client/message/progress_update.dart';
import 'package:ascensore_client/model/load.dart';
import 'package:ascensore_client/model/special_card.dart';
import 'package:ascensore_client/state/progress.dart';
import 'package:fake_async/fake_async.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The server decides: what is here is only what it said last.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late DateTime now;
  late Progress progress;
  late List<(String, Map<String, dynamic>)> sent;
  late List<String> notices;
  late bool online;

  Progress create() => Progress(now: () => now)
    ..connect(
      send: (command) {
        if (online) sent.add((command.commandType, command.executable));
        return online;
      },
      notify: (text) => notices.add(text),
    );

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    now = DateTime(2026, 5, 4, 10);
    sent = [];
    notices = [];
    online = true;
    progress = create();
  });

  void server([Map<String, dynamic> changes = const {}]) => progress.handleProgressUpdate(ProgressUpdate.fromJson({
        'trophies': 0,
        'coins': 0,
        'owned': ['doubleRide', 'brake'],
        'deck': ['doubleRide', 'brake'],
        'loads': <dynamic>[],
        'claimed': <int>[],
        'shopCards': ['joker', 'swap', 'stairs'],
        'shopMillisLeft': const Duration(hours: 14).inMilliseconds,
        ...changes,
      }));

  void answer([Map<String, dynamic> changes = const {}]) => server({...changes, 'isAnswer': true});

  test('a new player starts on the ground floor with two cards', () {
    expect((progress.trophies, progress.coins, progress.floor), (0, 0, 1));
    expect(progress.deck, [SpecialCard.doubleRide, SpecialCard.brake]);
    expect(progress.owned, progress.deck);
    expect(progress.shopCards, isEmpty, reason: 'the server chooses them');
    expect(progress.hasNews, isFalse);
  });

  test('what the server says replaces what was here, skipping what this version does not know', () {
    server({
      'trophies': 125,
      'coins': 340,
      'owned': ['doubleRide', 'brake', 'joker', 'fromTheFuture'],
      'deck': ['joker'],
      'loads': [
        {'id': 4, 'kind': 'chest', 'millisLeft': const Duration(hours: 5).inMilliseconds},
        {'id': 6, 'kind': 'parcel'},
        {'id': 7, 'kind': 'container'},
      ],
      'claimed': [2],
    });
    expect((progress.trophies, progress.coins, progress.floor), (125, 340, 4));
    expect(progress.owned, [SpecialCard.doubleRide, SpecialCard.brake, SpecialCard.joker]);
    expect(progress.deck, [SpecialCard.joker]);
    expect(progress.loads.map((load) => (load.id, load.kind)), [(4, LoadKind.chest), (6, LoadKind.parcel)]);
    expect([for (var i = 1; i <= 10; i++) i].where(progress.canClaim), [3, 4]);
    expect(progress.shopCards, hasLength(3));
  });

  test('a load climbs a floor an hour, by the time the server gave it', () {
    server({
      'loads': [
        {'id': 4, 'kind': 'chest', 'millisLeft': const Duration(hours: 5).inMilliseconds},
      ],
    });
    final climbing = progress.climbing!;
    expect(progress.climbOf(climbing), 0.5);
    expect(climbing.timeLeftAt(now), const Duration(hours: 5));
    expect(progress.hasNews, isFalse);
    now = now.add(const Duration(hours: 5) - const Duration(milliseconds: 1));
    expect(progress.hasArrived(climbing), isFalse);
    now = now.add(const Duration(milliseconds: 1));
    expect(progress.hasArrived(climbing), isTrue);
    expect(progress.hasNews, isTrue);
  });

  test('nothing changes until the server answers', () {
    fakeAsync((async) {
      server({'coins': 700});
      Gained? gained;
      progress.buyCard(SpecialCard.joker).then((value) => gained = value);
      async.flushMicrotasks();
      expect(sent.single.$1, 'BUY_CARD');
      expect(sent.single.$2, {'card': 'joker'});
      expect(progress.coins, 700);
      expect(progress.owned, isNot(contains(SpecialCard.joker)));

      answer({
        'coins': 100,
        'owned': ['doubleRide', 'brake', 'joker'],
        'gained': {
          'cards': [
            {'card': 'joker', 'twinCoins': 0},
          ],
          'coins': 0,
        },
      });
      async.flushMicrotasks();
      expect(progress.coins, 100);
      expect(progress.owned, contains(SpecialCard.joker));
      expect(gained?.cards, [(card: SpecialCard.joker, twinCoins: 0)]);
      expect(notices, isEmpty);
    });
  });

  test('a refusal is told in the words of the server', () {
    fakeAsync((async) {
      server({'coins': 40});
      var answered = false;
      progress.buyLoad(LoadKind.parcel).then((gained) {
        answered = true;
        expect(gained, isNull);
      });
      async.flushMicrotasks();
      answer({'coins': 40, 'error': 'Ti mancano 60 denari'});
      async.flushMicrotasks();
      expect(answered, isTrue);
      expect(notices, ['Ti mancano 60 denari']);
    });
  });

  test('every action is a request with only what the player chose', () {
    fakeAsync((async) {
      server({
        'loads': [
          {'id': 9, 'kind': 'parcel'},
        ],
      });
      final load = progress.loads.single;
      for (final (action, type, fields) in [
        (() => progress.sendUp(load), 'SEND_UP_LOAD', {'load': 9}),
        (() => progress.openLoad(load), 'OPEN_LOAD', {'load': 9}),
        (() => progress.buyLoad(LoadKind.chest), 'BUY_LOAD', {'kind': 'chest'}),
        (() => progress.claim(3), 'CLAIM_FLOOR', {'floor': 3}),
      ]) {
        Gained? gained;
        action().then((value) => gained = value);
        async.flushMicrotasks();
        expect(sent.last.$1, type);
        expect(sent.last.$2, fields);
        answer();
        async.flushMicrotasks();
        expect(gained, isNotNull, reason: '$type: done, with nothing to show');
      }
    });
  });

  test('a second tap before the answer does nothing', () {
    fakeAsync((async) {
      server({'coins': 700});
      progress.buyLoad(LoadKind.parcel);
      progress.buyLoad(LoadKind.parcel);
      progress.claim(2);
      async.flushMicrotasks();
      expect(sent, hasLength(1));
      answer();
      async.flushMicrotasks();
      progress.buyLoad(LoadKind.parcel);
      async.flushMicrotasks();
      expect(sent, hasLength(2));
      expect(notices, isEmpty);
      answer();
    });
  });

  test('without a connection, or an answer, the player is told and nothing changes', () {
    fakeAsync((async) {
      server({'coins': 700});
      online = false;
      progress.buyLoad(LoadKind.parcel);
      async.flushMicrotasks();
      expect(notices, hasLength(1));

      online = true;
      progress.buyLoad(LoadKind.parcel);
      async.elapse(Progress.answerTime);
      expect(notices, hasLength(2), reason: 'the server never answered');

      progress.buyLoad(LoadKind.parcel);
      async.flushMicrotasks();
      progress.stopWaiting();
      async.flushMicrotasks();
      expect(notices, hasLength(3), reason: 'the connection was lost');
      expect(progress.coins, 700);

      // The answer was only late
      answer({'coins': 600});
      expect(progress.coins, 600);
      expect(async.pendingTimers, isEmpty);
    });
  });

  test('the shop asks for its new cards once the day is over', () {
    fakeAsync((async) {
      progress.refreshShop();
      expect(sent, isEmpty, reason: 'there is no shop yet');
      server();
      now = now.add(const Duration(hours: 13));
      progress.refreshShop();
      expect(sent, isEmpty);
      now = now.add(const Duration(hours: 1));
      progress
        ..refreshShop()
        ..refreshShop();
      expect(sent.map((command) => command.$1), ['PROGRESS_REQUEST']);
      answer({
        'shopCards': ['peephole', 'swap', 'stairs'],
      });
      async.flushMicrotasks();
      expect(progress.shopCards.first, SpecialCard.peephole);
      progress.refreshShop();
      expect(sent, hasLength(1));
      expect(notices, isEmpty);
    });
  });

  group('the deck', () {
    test('holds two unlocked cards', () {
      progress.addToDeck(SpecialCard.joker);
      expect(progress.deck, [SpecialCard.doubleRide, SpecialCard.brake], reason: 'not unlocked');
      server({
        'owned': ['doubleRide', 'brake', 'joker'],
      });
      progress.addToDeck(SpecialCard.joker);
      expect(progress.deck, hasLength(2), reason: 'full');
      progress.addToDeck(SpecialCard.joker, instead: SpecialCard.doubleRide);
      expect(progress.deck, [SpecialCard.joker, SpecialCard.brake]);
      progress.removeFromDeck(SpecialCard.brake);
      progress.addToDeck(SpecialCard.doubleRide);
      expect(progress.deck, [SpecialCard.joker, SpecialCard.doubleRide]);
    });

    test('is sent to the server once, and again only if it changed meanwhile', () {
      fakeAsync((async) {
        server();
        progress.removeFromDeck(SpecialCard.brake);
        async.flushMicrotasks();
        expect(sent.map((command) => command.$2), [
          {
            'cards': ['doubleRide'],
          },
        ]);
        progress.removeFromDeck(SpecialCard.doubleRide);
        expect(sent, hasLength(1), reason: 'one request at a time');
        answer({
          'deck': ['doubleRide'],
        });
        expect(progress.deck, isEmpty, reason: 'the choice of the player is newer');
        async.flushMicrotasks();
        expect(sent, hasLength(2));
        answer({'deck': <String>[]});
        async.flushMicrotasks();
        expect(progress.deck, isEmpty);
        server({'deck': <String>[]});
        async.flushMicrotasks();
        expect(sent, hasLength(2));
      });
    });

    test('can be changed without a connection, and reaches the server at the next login', () async {
      online = false;
      await progress.load();
      progress.removeFromDeck(SpecialCard.brake);
      await pumpEventQueue();
      expect(notices, isEmpty);

      online = true;
      progress = create();
      await progress.load();
      expect(progress.deck, [SpecialCard.doubleRide]);
      server();
      expect(progress.deck, [SpecialCard.doubleRide]);
      expect(sent.single.$1, 'SET_DECK');
      answer({
        'deck': ['doubleRide'],
      });
    });

    test('that the server refuses goes back to the last good one', () {
      fakeAsync((async) {
        server({
          'owned': ['doubleRide', 'brake', 'joker'],
        });
        progress.addToDeck(SpecialCard.joker, instead: SpecialCard.brake);
        async.flushMicrotasks();
        answer({'error': 'no'});
        async.flushMicrotasks();
        expect(progress.deck, [SpecialCard.doubleRide, SpecialCard.brake]);
        expect(sent, hasLength(1));
      });
    });

    test('goes before the next request', () {
      fakeAsync((async) {
        server({'coins': 700});
        progress.removeFromDeck(SpecialCard.brake);
        progress.buyLoad(LoadKind.parcel);
        async.flushMicrotasks();
        expect(sent.map((command) => command.$1), ['SET_DECK']);
        answer({
          'deck': ['doubleRide'],
        });
        async.flushMicrotasks();
        expect(sent.map((command) => command.$1), ['SET_DECK', 'BUY_LOAD']);
        answer({
          'deck': ['doubleRide'],
        });
        async.flushMicrotasks();
        expect(sent, hasLength(2));
        expect(progress.deck, [SpecialCard.doubleRide]);
      });
    });
  });

  test('the leaderboard comes from the server', () {
    fakeAsync((async) {
      Leaderboard? leaderboard;
      progress.leaderboard().then((value) => leaderboard = value);
      async.flushMicrotasks();
      expect(sent.single.$1, 'LEADERBOARD_REQUEST');
      progress.handleLeaderboard(Leaderboard.fromJson(const {
        'players': [
          {'place': 1, 'nickname': 'bob', 'trophies': 90},
        ],
        'place': 7,
        'trophies': 20,
      }));
      async.flushMicrotasks();
      expect(leaderboard?.players, [(place: 1, nickname: 'bob', trophies: 90)]);
      expect(leaderboard?.place, 7);
    });
  });

  group('on the device', () {
    test('the last copy is there before the connection', () async {
      await progress.load();
      server({
        'trophies': 125,
        'coins': 340,
        'owned': ['doubleRide', 'brake', 'joker'],
        'deck': ['joker'],
        'loads': [
          {'id': 4, 'kind': 'chest', 'millisLeft': const Duration(hours: 5).inMilliseconds},
          {'id': 5, 'kind': 'parcel'},
        ],
        'claimed': [2],
      });
      await pumpEventQueue();

      final again = create();
      await again.load();
      expect((again.trophies, again.coins, again.floor), (125, 340, 4));
      expect(again.owned, progress.owned);
      expect(again.deck, progress.deck);
      expect(again.shopCards, progress.shopCards);
      expect(again.loads.map((load) => (load.id, load.kind, load.arrivesAt)),
          progress.loads.map((load) => (load.id, load.kind, load.arrivesAt)));
      expect(again.canClaim(2), isFalse);
    });

    test('a copy that was tampered with is worth nothing', () async {
      server();
      await progress.load();
      server();
      await pumpEventQueue();
      final store = await SharedPreferences.getInstance();
      await store.setString('account', store.getString('account')!.replaceFirst('"coins":0', '"coins":99999'));
      final cheater = create();
      await cheater.load();
      expect(cheater.coins, 99999);

      unawaited(cheater.buyCard(SpecialCard.joker));
      expect(cheater.owned, isNot(contains(SpecialCard.joker)), reason: 'only the server gives cards');
      progress = cheater;
      answer({'error': 'Ti mancano 600 denari'});
      expect(cheater.coins, 0);
    });

    test('an unreadable copy is ignored as a whole', () async {
      SharedPreferences.setMockInitialValues({'account': '{"trophies": 500, "coins": "many"}'});
      await progress.load();
      expect((progress.trophies, progress.coins), (0, 0));
      expect(progress.deck, hasLength(2));
    });

    test('signing out forgets it', () async {
      await progress.load();
      server({'trophies': 125, 'coins': 340});
      progress.forget();
      await pumpEventQueue();
      expect((progress.trophies, progress.coins), (0, 0));
      expect(progress.shopCards, isEmpty);
      final again = create();
      await again.load();
      expect(again.trophies, 0);
    });
  });
}
