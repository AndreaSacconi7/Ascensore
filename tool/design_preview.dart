// Design preview: the real app driven by scripted server messages, no server or Supabase account needed.
//
//   flutter build web -t tool/design_preview.dart -o /tmp/preview
//   open <served preview>/?s=play
//
// Scenarios: login (email accounts, off in the app), welcome (menu with no profile yet), nickname, menu, waiting, bet, bet10, play, left, trick, peak, setresult, gameover, offline, replaced, reconnecting.
// With special cards: home (a player who has won something; the other pages are one tap away), arrived (a load to open), before, special, joker, announce, peephole, ban, wild, recharge, offline-special.
import 'dart:async';

import 'package:ascensore_client/app.dart';
import 'package:ascensore_client/model/load.dart';
import 'package:ascensore_client/model/special_card.dart';
import 'package:ascensore_client/state/app_controller.dart';
import 'package:ascensore_client/state/app_providers.dart';
import 'package:ascensore_client/state/progress.dart';
import 'package:ascensore_client/state/settings.dart';
import 'package:flutter/material.dart';

import '../test/support/fakes.dart';

Map<String, dynamic> card(String seed, int value) => {'seed': seed, 'value': value};

Future<void> main() async {
  final scenario = Uri.base.queryParameters['s'] ?? 'play';
  final auth = FakeAuthService(token: scenario == 'login' || scenario == 'welcome' ? null : 'preview-token');
  // What the player has won lasts until the page is closed: a fake account answers the menu's requests
  var ahead = Duration.zero;
  DateTime now() => DateTime.now().add(ahead);
  final account = FakeAccount(now: now, trophies: 85, coins: 700)
    ..leaderboard = {
      'players': [
        for (final (i, name) in ['gino', 'pina', 'tonio', 'nonna_carla', 'il_barista', 'zio_peppe'].indexed)
          {'place': i == 2 ? 2 : i + 1, 'nickname': name, 'trophies': i == 2 ? 610 : 730 - i * 120},
      ],
      'place': 34,
      'trophies': 85,
    };
  final connector = FakeConnector(account);
  final progress = Progress(now: now);
  final settings = Settings();
  if (scenario == 'home' || scenario == 'arrived') {
    settings
      ..specialCards = true
      ..players = 4;
    account
      ..addLoad(LoadKind.parcel)
      ..addLoad(LoadKind.chest)
      ..claimed.add(2)
      ..answer('SEND_UP_LOAD', {'load': 1});
    ahead = scenario == 'home' ? const Duration(minutes: 70) : const Duration(hours: 10);
  }
  // Pauses never end, so trick and set results stay on screen
  final app = AppController(
    auth: auth,
    connector: connector.call,
    // The login page only exists with email accounts, which are off in the app for now
    emailAccounts: scenario == 'login',
    trickDisplayTime: const Duration(hours: 1),
    setResultDisplayTime: const Duration(hours: 1),
    specialDisplayTime: const Duration(hours: 1),
    progress: progress,
  );
  final match = app.match;
  runApp(AppProviders(app: app, settings: settings, child: const AscensoreApp()));
  if (scenario == 'login' || scenario == 'welcome') return;

  // The login page resumes the saved session, which opens the (fake) connection
  while (connector.connections.isEmpty) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  final server = connector.last;
  Future<void> send(String type, [Map<String, dynamic> executable = const {}]) async {
    server.receive(type, executable);
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }

  Future<void> login() async {
    server.login('andrea');
    await Future<void>.delayed(const Duration(milliseconds: 40));
  }

  // Joins a match and jumps to a set through the reconnection message, which sets the state without pauses
  Future<void> start(List<String> players,
      {int setsPlayed = 0, int handSize = 1, Map<String, int> points = const {}}) async {
    await login();
    match.joinGame();
    await send('STARTING_GAME', {'connectedPlayers': players, 'maxHandSize': 10});
    await send('INFO_AFTER_RECONNECTION', {
      'set': handSize,
      'round': 0,
      'setsPlayed': setsPlayed,
      'maxHandSize': 10,
      'scores': points,
      'bets': <String, int>{},
      'roundsWon': <String, int>{},
      'playedCards': <String, dynamic>{},
    });
    for (final p in match.game!.players) {
      p.hasBet = false;
    }
  }

  // Fifth hand of four in the mode with special cards, before anyone bets
  Future<void> startSpecial(Map<SpecialCard, int> mine) async {
    await start(['andrea', 'gino', 'pina', 'tonio'],
        setsPlayed: 4, handSize: 5, points: {'andrea': 50, 'gino': 20, 'pina': 40, 'tonio': -10});
    await send('HAND_UPDATE', {
      'cards': [card('CUPS', 3), card('COINS', 10), card('CUPS', 8), card('SWORDS', 1), card('STICKS', 5)],
    });
    await send('BRISCOLA_UPDATE', {'briscolaCard': card('SWORDS', 6)});
    await send('SPECIAL_CARDS_UPDATE', {
      'cards': [
        for (final MapEntry(key: card, value: wait) in mine.entries) {'card': card.name, 'wait': wait},
      ],
      'charged': {'andrea': 2, 'gino': 2, 'pina': 1, 'tonio': 0},
      'counts': {'andrea': 2, 'gino': 2, 'pina': 2, 'tonio': 2},
    });
  }

  switch (scenario) {
    case 'home' || 'arrived':
      await login();
    case 'before':
      await startSpecial({SpecialCard.swap: 0, SpecialCard.brake: 0});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'SPECIAL'});
    case 'special':
      await startSpecial({SpecialCard.doubleRide: 0, SpecialCard.joker: 2});
      match.game!.playerNamed('andrea')!.bannedBet = 2;
      match.game!.playerNamed('gino')!.effect = SpecialCard.brake;
      await send('SETTED_BET', {'nickname': 'gino', 'bet': 1});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'BET'});
    case 'ban':
      await startSpecial({SpecialCard.outOfOrder: 0, SpecialCard.joker: 2});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'BET'});
    case 'joker' || 'wild':
      await startSpecial({SpecialCard.joker: 0, SpecialCard.floorChange: 0});
      match.game!.playerOrder = match.game!.playersInOrder(['pina', 'tonio', 'andrea', 'gino']);
      for (final (p, bet) in [('andrea', 2), ('gino', 1), ('pina', 2), ('tonio', 1)]) {
        await send('SETTED_BET', {'nickname': p, 'bet': bet});
      }
      await send('PLAYED_CARD', {'nickname': 'pina', 'playedCard': card('CUPS', 10)});
      await send('PLAYED_CARD', {
        'nickname': 'tonio',
        'playedCard': {...card('CUPS', 1), 'wild': true},
      });
      if (scenario == 'wild') {
        match.game!.playerNamed('andrea')!.effect = SpecialCard.doubleRide;
        await send('HAND_UPDATE', {
          'cards': [
            {...card('SWORDS', 1), 'wild': true},
            card('COINS', 10),
            card('CUPS', 8),
            card('SWORDS', 1),
            card('STICKS', 5),
          ],
        });
      }
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'PUT'});
    case 'announce':
      await startSpecial({SpecialCard.doubleRide: 0, SpecialCard.joker: 0});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'gino', 'playerState': 'SPECIAL'});
      await send('SPECIAL_CARD_USED', {'nickname': 'gino', 'card': 'newBriscola', 'briscola': 'STICKS'});
    case 'peephole':
      await startSpecial({SpecialCard.peephole: 0, SpecialCard.joker: 0});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'BET'});
      await send('SHOWN_HAND', {
        'nickname': 'pina',
        'cards': [card('COINS', 2), card('CUPS', 1), card('STICKS', 7), card('SWORDS', 9), card('SWORDS', 4)],
      });
    case 'recharge':
      await startSpecial({SpecialCard.brake: 5, SpecialCard.floorChange: 1});
      for (final (p, bet) in [('andrea', 2), ('gino', 1), ('pina', 2), ('tonio', 1)]) {
        await send('SETTED_BET', {'nickname': p, 'bet': bet});
      }
      for (final (p, won) in [('andrea', 1), ('gino', 1), ('pina', 2), ('tonio', 1)]) {
        match.game!.playerNamed(p)!.roundsWon = won;
      }
      match.game!.playerNamed('andrea')!.effect = SpecialCard.brake;
      await send('SPECIAL_CARDS_UPDATE', {
        'cards': [
          {'card': 'brake', 'wait': 4},
          {'card': 'floorChange', 'wait': 0},
        ],
        'charged': {'andrea': 1, 'gino': 2, 'pina': 2, 'tonio': 1},
        'counts': {'andrea': 2, 'gino': 2, 'pina': 2, 'tonio': 2},
      });
      await send('END_SET', {
        'nextSetNumber': 6,
        'setsPlayed': 5,
        'nextPlayerOrderAndScore': {'gino': 40, 'pina': 70, 'tonio': 10, 'andrea': 50},
      });
    case 'offline-special':
      await login();
      match.playOffline(bots: 3, deck: SpecialCard.values.take(2).toList());
    case 'nickname':
      // The nickname is asked when the player goes online for the first time
      unawaited(app.playOnline());
      await send('PLAYER_INFO_RESPONSE',
          {'nickname': '', 'isLogged': false, 'needsNickname': true, 'error': 'NICKNAME_MISSING'});
    case 'menu':
      await login();
    case 'waiting':
      await login();
      match.joinGame(players: 4);
      await send('JOIN_GAME_RESPONSE', {'nickname': 'andrea', 'isJoined': true, 'playersPerMatch': 4});
      await send('WAITING_ROOM_UPDATE', {
        'playersPerMatch': 4,
        'players': ['carol', 'andrea']
      });
    case 'bet':
      // Third set, going up: 3 cards each; Bob and Carol have bet, it is your turn and you bet last
      await start(['bob', 'carol', 'andrea'],
          setsPlayed: 2, handSize: 3, points: {'bob': 30, 'carol': -10, 'andrea': 20});
      await send('HAND_UPDATE', {
        'cards': [card('COINS', 1), card('CUPS', 9), card('SWORDS', 4)]
      });
      await send('BRISCOLA_UPDATE', {'briscolaCard': card('COINS', 7)});
      await send('SETTED_BET', {'nickname': 'bob', 'bet': 1});
      await send('SETTED_BET', {'nickname': 'carol', 'bet': 1});
      await send('PLAYER_STATE_UPDATE',
          {'nickname': 'andrea', 'playerState': 'BET', 'turnMillisLeft': 21000, 'turnMillis': 30000});
    case 'play':
      // Fifth set with four players: Carol and Dave have played, you must follow cups
      await start(['carol', 'dave', 'andrea', 'bob'],
          setsPlayed: 4, handSize: 5, points: {'carol': 40, 'dave': 20, 'andrea': 50, 'bob': -10});
      await send('HAND_UPDATE', {
        'cards': [card('CUPS', 3), card('COINS', 10), card('CUPS', 8), card('SWORDS', 1), card('STICKS', 5)],
      });
      await send('BRISCOLA_UPDATE', {'briscolaCard': card('SWORDS', 6)});
      for (final (p, bet) in [('carol', 2), ('dave', 1), ('andrea', 2), ('bob', 1)]) {
        await send('SETTED_BET', {'nickname': p, 'bet': bet});
      }
      await send('PLAYED_CARD', {'nickname': 'carol', 'playedCard': card('CUPS', 10)});
      await send('PLAYED_CARD', {'nickname': 'dave', 'playedCard': card('CUPS', 2)});
      // Eight seconds left of thirty: the countdown is in its red, final part
      await send('PLAYER_STATE_UPDATE',
          {'nickname': 'andrea', 'playerState': 'PUT', 'turnMillisLeft': 8000, 'turnMillis': 30000});
    case 'trick':
      // Two players: the trick is complete and stays on the table, highlighting the winner
      await start(['bob', 'andrea'], setsPlayed: 3, handSize: 4, points: {'bob': 20, 'andrea': 30});
      await send('HAND_UPDATE', {
        'cards': [card('COINS', 2), card('CUPS', 5), card('STICKS', 7), card('SWORDS', 9)]
      });
      await send('BRISCOLA_UPDATE', {'briscolaCard': card('STICKS', 4)});
      await send('SETTED_BET', {'nickname': 'bob', 'bet': 2});
      await send('SETTED_BET', {'nickname': 'andrea', 'bet': 1});
      await send('PLAYED_CARD', {'nickname': 'bob', 'playedCard': card('COINS', 9)});
      await send('PLAYED_CARD', {'nickname': 'andrea', 'playedCard': card('COINS', 3)});
      await send('END_ROUND', {
        'nextRoundNumber': 1,
        'nextPlayerOrderAndTaken': {'andrea': 1, 'bob': 0}
      });
    case 'peak':
      // Tenth set: 10 cards each and no briscola until someone leads
      await start(['andrea', 'bob'], setsPlayed: 9, handSize: 10, points: {'bob': 110, 'andrea': 90});
      await send('HAND_UPDATE', {
        'cards': [
          card('COINS', 1),
          card('COINS', 8),
          card('CUPS', 3),
          card('CUPS', 6),
          card('CUPS', 10),
          card('SWORDS', 2),
          card('SWORDS', 9),
          card('STICKS', 1),
          card('STICKS', 4),
          card('STICKS', 7),
        ],
      });
      await send('BRISCOLA_UPDATE');
      await send('SETTED_BET', {'nickname': 'andrea', 'bet': 4});
      await send('SETTED_BET', {'nickname': 'bob', 'bet': 5});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'PUT'});
    case 'bet10':
      // Betting with a full hand of 10: eleven options, the hand still visible
      await start(['bob', 'andrea'], setsPlayed: 9, handSize: 10, points: {'bob': 110, 'andrea': 90});
      await send('HAND_UPDATE', {
        'cards': [
          card('COINS', 1),
          card('COINS', 8),
          card('CUPS', 3),
          card('CUPS', 6),
          card('CUPS', 10),
          card('SWORDS', 2),
          card('SWORDS', 9),
          card('STICKS', 1),
          card('STICKS', 4),
          card('STICKS', 7),
        ],
      });
      await send('BRISCOLA_UPDATE');
      await send('SETTED_BET', {'nickname': 'bob', 'bet': 4});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'BET'});
    case 'left':
      // Four players, Dave has left: the match goes on with three
      await start(['carol', 'dave', 'andrea', 'bob'],
          setsPlayed: 4, handSize: 5, points: {'carol': 40, 'dave': 20, 'andrea': 50, 'bob': -10});
      await send('HAND_UPDATE', {
        'cards': [card('CUPS', 3), card('COINS', 10), card('CUPS', 8), card('SWORDS', 1), card('STICKS', 5)],
      });
      await send('BRISCOLA_UPDATE', {'briscolaCard': card('SWORDS', 6)});
      for (final (p, bet) in [('carol', 2), ('dave', 1), ('andrea', 2), ('bob', 1)]) {
        await send('SETTED_BET', {'nickname': p, 'bet': bet});
      }
      await send('PLAYED_CARD', {'nickname': 'carol', 'playedCard': card('CUPS', 10)});
      await send('PLAYER_EXIT_GAME', {'nickname': 'dave'});
      await send('PLAYER_STATE_UPDATE', {'nickname': 'andrea', 'playerState': 'PUT'});
    case 'setresult':
      await start(['bob', 'andrea'], setsPlayed: 5, handSize: 6);
      await send('SETTED_BET', {'nickname': 'andrea', 'bet': 2});
      await send('SETTED_BET', {'nickname': 'bob', 'bet': 2});
      match.game!.playerNamed('andrea')!.roundsWon = 2;
      match.game!.playerNamed('bob')!.roundsWon = 4;
      await send('END_SET', {
        'nextSetNumber': 7,
        'setsPlayed': 6,
        'nextPlayerOrderAndScore': {'andrea': 30, 'bob': -20}
      });
    case 'gameover':
      await start(['bob', 'andrea', 'carol']);
      await send('END_GAME', {
        'gameResult': {'andrea': 180, 'carol': 150, 'bob': 90}
      });
      await send('MATCH_REWARDS', {'trophies': 30, 'coins': 120, 'load': 'suitcase', 'liftFull': false});
    case 'offline':
      // A real offline match: the local engine and three bots play, the human is on turn in a moment
      await login();
      match.playOffline(bots: 3);
    case 'replaced':
      await start(['bob', 'andrea'], setsPlayed: 2, handSize: 3);
      await send('SESSION_REPLACED');
    case 'reconnecting':
      await start(['bob', 'andrea'], setsPlayed: 2, handSize: 3);
      await send('HAND_UPDATE', {
        'cards': [card('COINS', 1), card('CUPS', 9), card('SWORDS', 4)]
      });
      await send('BRISCOLA_UPDATE', {'briscolaCard': card('COINS', 7)});
      connector.serverDown = true;
      server.drop();
  }
}
