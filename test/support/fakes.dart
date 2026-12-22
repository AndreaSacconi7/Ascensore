import 'dart:async';
import 'dart:convert';

import 'package:ascensore_client/auth/auth_service.dart';
import 'package:ascensore_client/model/load.dart';
import 'package:ascensore_client/model/special_card.dart';
import 'package:ascensore_client/network/game_connection.dart';

class FakeAuthService implements AuthService {
  String? token;
  bool signedOut = false;
  bool anonymous = false;
  int anonymousSignIns = 0;

  /// Anonymous sign-in fails (disabled in the project, or no network).
  bool anonymousFails = false;

  FakeAuthService({this.token});

  @override
  Future<String> signInAnonymously() async {
    if (anonymousFails) throw StateError('anonymous sign-ins are disabled');
    anonymousSignIns++;
    anonymous = true;
    return token = 'anon-token';
  }

  @override
  bool get isAnonymous => anonymous;

  @override
  Future<String?> currentAccessToken() async => token;

  @override
  Future<String> signIn(String email, String password) async => token = 'token-$email';

  @override
  Future<String?> signUp(String email, String password) async => token = 'token-$email';

  @override
  Future<void> signOut() async {
    signedOut = true;
    token = null;
  }
}

/// A connection the test drives: [receive] plays the server, [sent] records the commands.
class FakeConnection implements GameConnection {
  FakeConnection([this.account]);

  /// Answers the requests about what the player has won; without it, the test does.
  final FakeAccount? account;

  final _incoming = StreamController<String>();
  final List<Map<String, dynamic>> sent = [];
  bool closed = false;

  @override
  Stream<String> get incoming => _incoming.stream;

  @override
  void send(String text) {
    final command = jsonDecode(text) as Map<String, dynamic>;
    sent.add(command);
    final answer = account?.answer(command['commandType'] as String, command['executable'] as Map<String, dynamic>);
    if (answer != null) receive('PROGRESS_UPDATE', answer);
    if (command['commandType'] == 'LEADERBOARD_REQUEST') {
      if (account?.leaderboard case final leaderboard?) receive('LEADERBOARD', leaderboard);
    }
  }

  @override
  Future<void> close() async {
    closed = true;
    unawaited(_incoming.close());
  }

  /// The server sends a message.
  void receive(String messageType, [Map<String, dynamic> executable = const {}]) =>
      _incoming.add(jsonEncode({'messageType': messageType, 'executable': executable}));

  /// The server recognises the player, and says what they have won.
  void login(String nickname, {bool inMatch = false}) {
    receive(
        'PLAYER_INFO_RESPONSE', {'nickname': nickname, 'isLogged': true, 'needsNickname': false, 'inMatch': inMatch});
    if (account case final account?) receive('PROGRESS_UPDATE', account.state());
  }

  /// The connection drops (network change, server restart).
  void drop() => _incoming.close();

  List<String> get sentTypes => sent.map((c) => c['commandType'] as String).toList();
}

/// Hands out a new [FakeConnection] per connection attempt, or fails while [serverDown].
class FakeConnector {
  FakeConnector([this.account]);

  final FakeAccount? account;
  final List<FakeConnection> connections = [];
  bool serverDown = false;

  Future<GameConnection> call() async {
    if (serverDown) throw StateError('connection refused');
    final connection = FakeConnection(account);
    connections.add(connection);
    return connection;
  }

  FakeConnection get last => connections.last;
}

/// What the server keeps about a player, and how it answers, reduced to what the pages need: the real rules are tested
/// on the server.
class FakeAccount {
  FakeAccount({DateTime Function()? now, this.trophies = 0, this.coins = 0}) : now = now ?? DateTime.now;

  final DateTime Function() now;
  int trophies;
  int coins;
  List<SpecialCard> owned = [SpecialCard.doubleRide, SpecialCard.brake];
  List<SpecialCard> deck = [SpecialCard.doubleRide, SpecialCard.brake];
  final List<Load> loads = [];
  final List<int> claimed = [];
  List<SpecialCard> shopCards = [SpecialCard.peephole, SpecialCard.stairs, SpecialCard.joker];
  Duration shopTimeLeft = const Duration(hours: 14);

  /// The fields of LEADERBOARD; without them the test answers.
  Map<String, dynamic>? leaderboard;

  /// What comes out of the next load.
  List<SpecialCard> contents = [SpecialCard.peephole];

  var _lastLoad = 0;

  void addLoad(LoadKind kind) => loads.add(Load(++_lastLoad, kind));

  /// The fields of PROGRESS_UPDATE.
  Map<String, dynamic> state() => {
        'trophies': trophies,
        'coins': coins,
        'owned': [for (final card in owned) card.name],
        'deck': [for (final card in deck) card.name],
        'loads': [
          for (final load in loads)
            {
              'id': load.id,
              'kind': load.kind.name,
              if (load.onLift) 'millisLeft': load.timeLeftAt(now()).inMilliseconds,
            },
        ],
        'claimed': claimed,
        'shopCards': [for (final card in shopCards) card.name],
        'shopMillisLeft': shopTimeLeft.inMilliseconds,
        'isAnswer': false,
      };

  /// The answer to a request; null if it is not about the account.
  Map<String, dynamic>? answer(String type, Map<String, dynamic> request) {
    String? error;
    final cards = <Map<String, dynamic>>[];
    var found = 0;
    LoadKind? gainedLoad;
    void gain(SpecialCard card) {
      final twin = owned.contains(card);
      if (!twin) owned = [...owned, card];
      if (twin) coins += card.rarity.twinCoins;
      cards.add({'card': card.name, 'twinCoins': twin ? card.rarity.twinCoins : 0});
    }

    final load = loads.where((load) => load.id == request['load']).firstOrNull;
    switch (type) {
      case 'PROGRESS_REQUEST':
        break;
      case 'SEND_UP_LOAD':
        loads[loads.indexOf(load!)] = Load(load.id, load.kind, arrivesAt: now().add(Duration(hours: load.kind.hours)));
      case 'OPEN_LOAD':
        if (load == null || load.climbAt(now()) < 1) {
          error = 'Questo carico non è ancora in cima';
        } else {
          loads.remove(load);
          coins += found = 30;
          contents.forEach(gain);
        }
      case 'BUY_CARD':
        final card = SpecialCard.values.byName(request['card'] as String);
        if (coins < card.rarity.price) {
          error = 'Ti mancano ${card.rarity.price - coins} denari';
        } else {
          coins -= card.rarity.price;
          gain(card);
        }
      case 'BUY_LOAD':
        final kind = LoadKind.values.byName(request['kind'] as String);
        if (coins < kind.price) {
          error = 'Ti mancano ${kind.price - coins} denari';
        } else {
          coins -= kind.price;
          addLoad(gainedLoad = kind);
        }
      case 'CLAIM_FLOOR':
        final floor = request['floor'] as int;
        final gift = palaceFloors[floor - 1];
        if (gift.load != null && loads.length >= 3) {
          error = 'Montacarichi pieno: apri prima un carico';
        } else {
          claimed.add(floor);
          coins += found = gift.coins;
          if (gift.card case final card?) gain(card);
          if (gift.load case final kind?) addLoad(gainedLoad = kind);
        }
      case 'SET_DECK':
        deck = specialCardsNamed(request['cards']);
      default:
        return null;
    }
    return {
      ...state(),
      'isAnswer': true,
      if (error != null)
        'error': error
      else if (cards.isNotEmpty || found > 0 || gainedLoad != null)
        'gained': {'cards': cards, 'coins': found, if (gainedLoad != null) 'load': gainedLoad.name},
    };
  }
}
