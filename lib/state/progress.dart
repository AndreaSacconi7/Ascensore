import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../command/command.dart';
import '../message/leaderboard.dart';
import '../message/progress_update.dart';
import '../model/load.dart';
import '../model/special_card.dart';

/// What the player has won so far: trophies, coins, special cards, and the loads for the goods lift.
///
/// The game server keeps it and decides everything: what things cost, how long a load takes, what is inside it. This is
/// the last copy it sent. Every action is a request, and only the answer changes what is here; an action gives back
/// null when it was not done, and the player has been told why.
///
/// The copy is also saved on the device, for the menu and the offline matches of a player who is not connected.
class Progress extends ChangeNotifier {
  Progress({DateTime Function()? now}) : now = now ?? DateTime.now;

  final DateTime Function() now;

  static const _key = 'account';
  static const deckSize = 2;
  static const maxLoads = 3;

  // Only to tell the player: the server counts them
  static const exactBetCoins = 10;
  static const winCoins = 50;

  /// How long the server may take to answer.
  static const answerTime = Duration(seconds: 15);

  bool Function(Command command)? _send;
  void Function(String text)? _notify;

  SharedPreferences? _store;
  int _trophies = 0;
  int _coins = 0;
  List<SpecialCard> _owned = const [SpecialCard.doubleRide, SpecialCard.brake];
  List<SpecialCard> _deck = const [SpecialCard.doubleRide, SpecialCard.brake];
  List<Load> _loads = const [];
  Set<int> _claimed = const {};
  List<SpecialCard> _shopCards = const [];
  DateTime? _shopEnds;

  // The deck was changed here and the server has not confirmed it yet
  bool _deckUnsent = false;

  // The request waiting for its answer: one at a time
  Completer<Object?>? _pending;
  bool _busy = false;

  int get trophies => _trophies;
  int get coins => _coins;

  /// Special cards unlocked so far, and the ones brought to a match.
  List<SpecialCard> get owned => _owned;
  List<SpecialCard> get deck => _deck;
  List<Load> get loads => _loads;

  /// Today's cards in the shop; empty for a player the server has never met.
  List<SpecialCard> get shopCards => _shopCards;

  /// How to reach the server and the player. [send] is false if the player is not connected.
  void connect({required bool Function(Command command) send, required void Function(String text) notify}) {
    _send = send;
    _notify = notify;
  }

  ///// The server /////

  /// What the server says replaces what is here.
  void handleProgressUpdate(ProgressUpdate message) {
    final at = now();
    _trophies = message.trophies;
    _coins = message.coins;
    _owned = message.owned;
    _loads = [
      for (final (:id, :kind, :timeLeft) in message.loads)
        Load(id, kind, arrivesAt: timeLeft == null ? null : at.add(timeLeft)),
    ];
    _claimed = message.claimed;
    _shopCards = message.shopCards;
    _shopEnds = at.add(message.shopTimeLeft);
    // A deck chosen here in the meantime is newer than the server's
    if (!_deckUnsent) _deck = message.deck;
    _save();
    notifyListeners();
    if (message.isAnswer) {
      _complete(message);
    } else {
      _syncDeck();
    }
  }

  void handleLeaderboard(Leaderboard message) => _complete(message);

  /// The connection was lost, or is a new one: the answer the player was waiting for will not come.
  void stopWaiting() => _complete(null);

  /// The player signed out: this was theirs.
  void forget() {
    stopWaiting();
    final fresh = Progress();
    _trophies = fresh._trophies;
    _coins = fresh._coins;
    _owned = fresh._owned;
    _deck = fresh._deck;
    _loads = fresh._loads;
    _claimed = fresh._claimed;
    _shopCards = fresh._shopCards;
    _shopEnds = null;
    _deckUnsent = false;
    _store?.remove(_key).ignore();
    notifyListeners();
  }

  void _complete(Object? answer) {
    final pending = _pending;
    _pending = null;
    pending?.complete(answer);
  }

  // Sends a request and waits for its answer. Null if there is none
  Future<Object?> _request(Command command) async {
    final pending = _pending = Completer<Object?>();
    if (_send?.call(command) != true) {
      _pending = null;
      return null;
    }
    final timer = Timer(answerTime, () {
      if (_pending == pending) stopWaiting();
    });
    final answer = await pending.future;
    timer.cancel();
    return answer;
  }

  // Something the player wants to do. A second tap before the answer does nothing
  Future<Object?> _ask(Command command) async {
    if (_busy) return null;
    _busy = true;
    try {
      // The deck may be on its way
      await _pending?.future;
      final answer = await _request(command);
      if (answer == null) _notify?.call('Il server non risponde: controlla il collegamento e riprova.');
      return answer;
    } finally {
      _busy = false;
      _syncDeck();
    }
  }

  Future<Gained?> _change(Command command) async {
    final answer = await _ask(command);
    if (answer is! ProgressUpdate) return null;
    if (answer.error case final error?) {
      _notify?.call(error);
      return null;
    }
    return answer.gained ?? (cards: const <GainedCard>[], coins: 0, load: null);
  }

  ///// The goods lift /////

  bool get liftIsFull => _loads.length >= maxLoads;

  /// The load on the lift, climbing or arrived: one at a time.
  Load? get climbing => _loads.where((load) => load.onLift).firstOrNull;

  double climbOf(Load load) => load.climbAt(now());
  bool hasArrived(Load load) => climbOf(load) == 1;

  Future<Gained?> sendUp(Load load) => _change(Command.sendUpLoad(load.id));

  /// Takes what is inside a load that has arrived: the server draws it.
  Future<Gained?> openLoad(Load load) => _change(Command.openLoad(load.id));

  ///// The shop /////

  Future<Gained?> buyCard(SpecialCard card) => _change(Command.buyCard(card));

  Future<Gained?> buyLoad(LoadKind kind) => _change(Command.buyLoad(kind));

  /// Asks for the new cards of the shop once the day is over. Quietly: nobody asked for them.
  void refreshShop() {
    final ends = _shopEnds;
    if (ends == null || now().isBefore(ends) || _pending != null || _busy) return;
    _request(Command.progressRequest()).whenComplete(_syncDeck).ignore();
  }

  ///// The deck /////

  void removeFromDeck(SpecialCard card) => _chooseDeck([
        for (final other in _deck)
          if (other != card) other,
      ]);

  /// Adds an unlocked [card] to the deck, in the place of [instead] when it is full.
  void addToDeck(SpecialCard card, {SpecialCard? instead}) {
    if (!_owned.contains(card) || _deck.contains(card)) return;
    if (_deck.contains(instead)) {
      _chooseDeck([for (final other in _deck) other == instead ? card : other]);
    } else if (_deck.length < deckSize) {
      _chooseDeck([..._deck, card]);
    }
  }

  // Choosing among one's own cards wins nothing, so it also works without a connection: the server hears about it
  // when it can, and checks it again before every match
  void _chooseDeck(List<SpecialCard> cards) {
    _deck = List.unmodifiable(cards);
    _deckUnsent = true;
    _save();
    notifyListeners();
    _syncDeck();
  }

  Future<void> _syncDeck() async {
    if (!_deckUnsent || _pending != null || _busy) return;
    final sent = _deck;
    final answer = await _request(Command.setDeck(sent));
    if (answer is! ProgressUpdate) return;
    // Changed again in the meantime: that one is still to be sent
    if (!identical(sent, _deck)) return _syncDeck();
    _deckUnsent = false;
    _deck = answer.deck;
    _save();
    notifyListeners();
  }

  ///// The building /////

  /// The floor the trophies have taken the player to, from 1.
  int get floor => palaceFloors.where((floor) => _trophies >= floor.trophies).length;

  /// A gift is waiting on this floor.
  bool canClaim(int floor) => floor > 1 && floor <= this.floor && !_claimed.contains(floor);

  /// Takes the gift of a floor. A load needs room on the lift ([liftIsFull]).
  Future<Gained?> claim(int floor) => _change(Command.claimFloor(floor));

  /// Something to do on the home: a load to open or to send up, or a gift in the building.
  bool get hasNews => hasGifts || (climbing == null ? _loads.isNotEmpty : hasArrived(climbing!));

  bool get hasGifts => palaceFloors.indexed.any((entry) => canClaim(entry.$1 + 1));

  /// The players with the most trophies; null if the server cannot be reached.
  Future<Leaderboard?> leaderboard() async {
    final answer = await _ask(Command.leaderboardRequest());
    return answer is Leaderboard ? answer : null;
  }

  ///// Storage /////

  /// Reads the last copy. Without storage (a private browser window) there is none until the server sends it.
  Future<void> load() async {
    try {
      final store = _store = await SharedPreferences.getInstance();
      final saved = store.getString(_key);
      if (saved != null) _read(jsonDecode(saved) as Map<String, dynamic>);
      notifyListeners();
    } catch (e) {
      debugPrint('Progress not available: $e');
    }
  }

  void _read(Map<String, dynamic> json) {
    DateTime? time(dynamic millis) => millis == null ? null : DateTime.fromMillisecondsSinceEpoch(millis as int);
    final loads = [
      for (final load in (json['loads'] as List).cast<Map<String, dynamic>>())
        if (LoadKind.values.asNameMap()[load['kind']] case final kind?)
          Load(load['id'] as int, kind, arrivesAt: time(load['arrivesAt'])),
    ];
    final trophies = json['trophies'] as int, coins = json['coins'] as int;
    final owned = specialCardsNamed(json['owned']), deck = specialCardsNamed(json['deck']);
    final claimed = (json['claimed'] as List).cast<int>().toSet();
    final shopCards = specialCardsNamed(json['shopCards']);
    final shopEnds = time(json['shopEnds']);
    final deckUnsent = json['deckUnsent'] as bool;
    // Everything was readable: only now does it replace the start
    _trophies = trophies;
    _coins = coins;
    _owned = owned;
    _deck = deck;
    _loads = loads;
    _claimed = claimed;
    _shopCards = shopCards;
    _shopEnds = shopEnds;
    _deckUnsent = deckUnsent;
  }

  void _save() {
    List<String> names(Iterable<Enum> values) => values.map((value) => value.name).toList();
    final json = {
      'trophies': _trophies,
      'coins': _coins,
      'owned': names(_owned),
      'deck': names(_deck),
      'loads': [
        for (final load in _loads)
          {'id': load.id, 'kind': load.kind.name, 'arrivesAt': load.arrivesAt?.millisecondsSinceEpoch},
      ],
      'claimed': _claimed.toList(),
      'shopCards': names(_shopCards),
      'shopEnds': _shopEnds?.millisecondsSinceEpoch,
      'deckUnsent': _deckUnsent,
    };
    _store?.setString(_key, jsonEncode(json)).ignore();
  }

  @override
  void dispose() {
    _send = null;
    _notify = null;
    stopWaiting();
    super.dispose();
  }
}
