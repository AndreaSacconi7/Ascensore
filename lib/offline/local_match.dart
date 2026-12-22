import 'dart:async';
import 'dart:convert';
import 'dart:math';

import '../model/card_game.dart';
import '../model/game_rules.dart';
import '../model/player_state.dart';
import '../model/seed.dart';
import '../model/special_card.dart';
import '../model/special_rules.dart';
import '../state/pace.dart';
import 'bot.dart';

/// A match against computer opponents that runs on the device, with no server.
///
/// It follows the same rules as the server and speaks the same protocol: it receives the commands the
/// client would send (as JSON) and answers with the same messages, so the client's state, queue and screens
/// work unchanged. Bots think for [botDelay] before acting, and wait longer while the client is showing a finished
/// trick, the results of a hand or the ride to the next floor (see [Pace]).
///
/// With a [deck] of special cards it is a match in the mode `SPECIAL`, which adds to the protocol:
/// - commands `USE_SPECIAL_CARD` (a [SpecialMove]) and `PASS`;
/// - player states `SPECIAL` (before the bets) and `GIVE` (on a trick just taken), which wait for one of the two;
/// - messages `SPECIAL_CARDS_UPDATE` (your cards, and how many of the others' are charged), `SPECIAL_CARD_USED`, and
///   `SHOWN_HAND` (to whoever looks through the peephole).
class LocalMatch {
  LocalMatch({
    required String human,
    required List<String> botNames,
    required this.onMessage,
    List<SpecialCard>? deck,
    this.maxHandSize = 10,
    Random? random,
    this.botDelay = const Duration(milliseconds: 900),
  })  : _random = random ?? Random(),
        _brain = BotBrain(random),
        _special = deck != null {
    _seats = [
      _Seat(human, isBot: false, specials: deck ?? const []),
      for (final name in botNames)
        _Seat(name,
            isBot: true, specials: _special ? (List.of(BotBrain.specials)..shuffle(_random)).take(2) : const []),
    ];
    _order = List.of(_seats);
  }

  /// Receives every message for the human player, as the server would send it.
  final void Function(String json) onMessage;

  final int maxHandSize;
  final Duration botDelay;

  final Random _random;
  final BotBrain _brain;

  // Everyone has special cards, bots included
  final bool _special;

  late final List<_Seat> _seats;
  late List<_Seat> _order;
  int _setIndex = 0;
  int _round = 0;
  final List<CardGame> _trick = [];
  CardGame? _briscola;

  // Cards nobody was dealt: a new briscola comes from here
  List<CardGame> _stock = const [];

  // Plays any card in this trick
  _Seat? _free;
  bool _over = false;

  // What happens next, and the time to think that follows whatever the client is showing
  Timer? _timer;
  void Function()? _next;
  Duration _thinking = Duration.zero;

  // How the match goes on after the human's SPECIAL or GIVE, given the time the client is busy with their card
  void Function(Duration busy)? _resume;

  int get _handSize => GameRules.handSize(_setIndex, maxHandSize);
  bool get _isPeakSet => _handSize == maxHandSize;
  int get _totalSets => 2 * maxHandSize - 1;
  int get _betsPlaced => _seats.where((seat) => seat.hasBet).length;

  void start() {
    _emit('STARTING_GAME', {'connectedPlayers': _names(_order), 'maxHandSize': maxHandSize});
    if (_special) _emitSpecials();
    _deal();
    _emitHandAndBriscola();
    for (final seat in _seats) {
      _setState(seat, PlayerState.WAIT);
    }
    _startBetting(after: _ride);
  }

  /// A command from the human player, as JSON (SET_BET, PUT_CARD, USE_SPECIAL_CARD, PASS, LEAVE_GAME_REQUEST).
  void receive(String json) {
    if (_over) return;
    final command = jsonDecode(json) as Map<String, dynamic>;
    final executable = command['executable'] as Map<String, dynamic>? ?? const {};
    final human = _seats.first;
    switch (command['commandType']) {
      case 'SET_BET':
        _setBet(human, executable['bet'] as int);
      case 'PUT_CARD':
        _putCard(human, CardGame.fromJson(executable));
      case 'USE_SPECIAL_CARD':
        _useOnTurn(human, SpecialMove.fromJson(executable));
      case 'PASS':
        if (_resume != null) _goOn(human, Duration.zero);
      case 'LEAVE_GAME_REQUEST':
        dispose();
    }
  }

  /// The human moved on before the results of the hand were due to disappear: whoever waits for that starts now.
  void resultSeen() => _hurry(_ride);

  /// The human has seen enough of the hand they were looking at.
  void handSeen() => _hurry(Duration.zero);

  void dispose() {
    _over = true;
    _timer?.cancel();
  }

  ///// Moves /////

  void _setBet(_Seat seat, int bet) {
    if (seat.state != PlayerState.BET) {
      _reject(seat, 'Non è il tuo turno di scommettere');
      return;
    }
    if (bet < 0 || bet > _handSize || _forbiddenBets(seat).contains(bet)) {
      _reject(seat, 'Scommessa non valida');
      return;
    }
    seat
      ..bet = bet
      ..hasBet = true;
    _emit('SETTED_BET', {'nickname': seat.name, 'bet': bet});
    _setState(seat, PlayerState.WAIT);
    if (_betsPlaced < _seats.length) {
      _giveTurn(_order[_betsPlaced], PlayerState.BET);
    } else {
      _giveTurn(_order.first, PlayerState.PUT);
    }
  }

  // The last to bet may not make the bets add up; an opponent may have forbidden a number with a special card
  Set<int> _forbiddenBets(_Seat seat) {
    final isLast = _betsPlaced == _seats.length - 1;
    final others = _seats.fold<int>(0, (sum, s) => sum + s.bet);
    return {if (isLast) _handSize - others, if (seat.banned case final banned?) banned};
  }

  void _putCard(_Seat seat, CardGame card) {
    if (seat.state != PlayerState.PUT) {
      _reject(seat, 'Non è il tuo turno');
      return;
    }
    if (!seat.hand.contains(card)) {
      _reject(seat, 'Non hai questa carta');
      return;
    }
    if (seat != _free && !GameRules.isValidCard(leadCard: _trick.firstOrNull, hand: seat.hand, card: card)) {
      _reject(seat, 'Devi rispondere al seme della prima carta');
      return;
    }
    if (_trick.isEmpty && _isPeakSet) {
      // Peak set: the card leading the trick sets the briscola
      _briscola = card;
      _emit('BRISCOLA_UPDATE', {'briscolaCard': card.toJson()});
    }
    _trick.add(card);
    seat.hand.remove(card);
    _free = null;
    _emit('PLAYED_CARD', {'nickname': seat.name, 'playedCard': card.toJson()});
    _setState(seat, PlayerState.WAIT);
    if (_trick.length < _seats.length) {
      _giveTurn(_order[_trick.length], PlayerState.PUT);
    } else {
      _completeTrick();
    }
  }

  void _completeTrick() {
    final winner = _trickWinner;
    winner.tricks++;
    if (_usable(winner, SpecialMoment.trickWon).isNotEmpty) {
      if (!winner.isBot) {
        // Time to give the trick away. Those seconds are the ones it stays on the table
        _askHuman(winner, PlayerState.GIVE, (busy) => _closeTrick(after: busy));
        return;
      }
      if (winner.tricks > winner.bet) {
        _wait(Pace.lastTrick, Duration.zero, () {
          _use(winner, SpecialMove(SpecialCard.afterYou, target: _runnerUp.name));
          _closeTrick(after: Pace.special + Pace.trickGiven);
        });
        return;
      }
    }
    _closeTrick(after: Pace.trick);
  }

  // Whoever has the trick now: its winner, or the one it was given to
  _Seat? _givenTo;
  _Seat get _trickWinner => _givenTo ?? _order[GameRules.trickWinnerIndex(_trick, _briscola?.seed)];
  _Seat get _runnerUp {
    final winner = GameRules.trickWinnerIndex(_trick, _briscola?.seed);
    return _order[GameRules.trickWinnerIndex(_trick, _briscola?.seed, except: winner)];
  }

  // [after] is how long the client keeps the trick on the table
  void _closeTrick({required Duration after}) {
    final winner = _trickWinner, given = _givenTo != null;
    _givenTo = null;
    _round++;
    if (_round == _handSize) {
      _completeSet(after: given ? Pace.special : Duration.zero);
      return;
    }
    _trick.clear();
    _rotateTo(winner);
    if (_isPeakSet) {
      _briscola = null;
      _emit('BRISCOLA_UPDATE', {});
    }
    _emit('END_ROUND', {
      'nextRoundNumber': _round,
      'nextPlayerOrderAndTaken': {for (final s in _order) s.name: s.tricks},
    });
    _giveTurn(_order.first, PlayerState.PUT, after: after);
  }

  void _completeSet({required Duration after}) {
    for (final seat in _seats) {
      seat.score += SpecialRules.setScore(seat.bet, seat.tricks, seat.effect);
    }
    if (_setIndex == _totalSets - 1) {
      _endMatch();
      return;
    }
    _setIndex++;
    if (_special) {
      for (final seat in _seats) {
        final exact = seat.bet == seat.tricks;
        seat.specials = [
          for (final held in seat.specials) held.recharged(exactBet: exact, toTop: _isPeakSet),
        ];
      }
      _emitSpecials();
    }
    _round = 0;
    _trick.clear();
    for (final seat in _seats) {
      seat.startSet();
    }
    // Who bets first moves one seat round the table every set
    _rotateTo(_seats[_setIndex % _seats.length]);
    _deal();
    _emit('END_SET', {
      'nextSetNumber': _handSize,
      'setsPlayed': _setIndex,
      'nextPlayerOrderAndScore': {for (final s in _order) s.name: s.score},
    });
    _emitHandAndBriscola();
    _startBetting(after: after + Pace.setResult + _ride);
  }

  void _endMatch() {
    final standing = List.of(_seats)..sort((a, b) => b.score.compareTo(a.score));
    _emit('END_GAME', {
      'gameResult': {for (final s in standing) s.name: s.score},
    });
    dispose();
  }

  ///// Turns /////

  void _startBetting({required Duration after}) => _beforeBets(0, after);

  // In betting order, everyone from the [index]-th on may use a special card before the bets start
  void _beforeBets(int index, Duration after) {
    if (!_special || index == _order.length) {
      _giveTurn(_order.first, PlayerState.BET, after: after);
      return;
    }
    void next(Duration busy) => _beforeBets(index + 1, busy);
    final seat = _order[index];
    final usable = _usable(seat, SpecialMoment.beforeBets);
    if (seat.isBot) {
      final move = _brain.beforeBets(
        usable: usable,
        hand: seat.hand,
        briscola: _briscola?.seed,
        opponents: _names(_others(seat)),
      );
      if (move == null) return next(after);
      _wait(after, botDelay, () {
        _use(seat, move);
        next(Pace.special);
      });
    } else {
      // Cards that can be used while betting too are no reason to stop here
      if (!usable.contains(SpecialCard.swap) && !usable.contains(SpecialCard.newBriscola)) return next(after);
      _wait(after, Duration.zero, () => _askHuman(seat, PlayerState.SPECIAL, next));
    }
  }

  void _askHuman(_Seat human, PlayerState state, void Function(Duration busy) then) {
    _resume = then;
    _setState(human, state);
  }

  void _goOn(_Seat human, Duration busy, [void Function()? first]) {
    final resume = _resume!;
    _resume = null;
    _setState(human, PlayerState.WAIT);
    first?.call();
    resume(busy);
  }

  // [after] is how long the client is busy showing something before the turn really starts
  void _giveTurn(_Seat seat, PlayerState state, {Duration after = Duration.zero}) {
    _setState(seat, state);
    if (seat.isBot) _wait(after, botDelay, () => _botPlays(seat));
  }

  void _wait(Duration busy, Duration thinking, void Function() step) {
    _next = step;
    _thinking = thinking;
    _timer?.cancel();
    _timer = Timer(busy + thinking, step);
  }

  void _hurry(Duration busy) {
    if (_over || !(_timer?.isActive ?? false)) return;
    _wait(busy, _thinking, _next!);
  }

  Duration get _ride => Pace.ride(toTop: _isPeakSet);

  void _setState(_Seat seat, PlayerState state) {
    seat.state = state;
    _emit('PLAYER_STATE_UPDATE', {'nickname': seat.name, 'playerState': state.name});
  }

  void _botPlays(_Seat bot) {
    if (_over) return;
    final usable = _usable(bot, SpecialRules.momentOf(bot.state));
    final betting = bot.state == PlayerState.BET;
    final special = betting
        ? _brain.whileBetting(
            usable: usable,
            hand: bot.hand,
            briscola: _briscola?.seed,
            players: _seats.length,
            yetToBet: _names(_bannable(bot)),
          )
        : _brain.whilePlaying(
            usable: usable,
            hand: bot.hand,
            trick: _trick,
            briscola: _briscola?.seed,
            tricksNeeded: bot.bet - bot.tricks,
          );
    if (special != null) {
      _use(bot, special);
      _wait(Pace.special, botDelay, () => _botPlays(bot));
    } else if (betting) {
      _setBet(
          bot,
          _brain.chooseBet(
            hand: bot.hand,
            briscola: _briscola?.seed,
            players: _seats.length,
            forbidden: _forbiddenBets(bot),
          ));
    } else {
      _putCard(
          bot,
          _brain.chooseCard(
            hand: bot.hand,
            trick: _trick,
            briscola: _briscola?.seed,
            tricksNeeded: bot.bet - bot.tricks,
            free: bot == _free,
          ));
    }
  }

  ///// Special cards /////

  Set<SpecialCard> _usable(_Seat seat, SpecialMoment? moment) => {
        for (final held in seat.specials)
          if (_whyNot(seat, held, moment) == null) held.card,
      };

  String? _whyNot(_Seat seat, HeldSpecial held, SpecialMoment? moment) => SpecialRules.whyNot(
        held,
        moment: moment,
        usedInHand: seat.usedInSet == _setIndex,
        handSize: _handSize,
        isPeakSet: _isPeakSet,
        isFirstTrick: _round == 0,
        canBan: _bannable(seat).isNotEmpty,
        mustFollow: seat != _free && GameRules.mustFollow(leadCard: _trick.firstOrNull, hand: seat.hand),
      );

  // The human uses a card: in their own turn, which goes on, or when asked, and then the match does
  void _useOnTurn(_Seat seat, SpecialMove move) {
    final held = seat.specials.where((held) => held.card == move.card).firstOrNull;
    final problem = held == null
        ? 'Non hai questa carta speciale'
        : _whyNot(seat, held, SpecialRules.momentOf(seat.state)) ??
            (_isComplete(seat, move) ? null : 'Mossa non valida');
    if (problem != null) {
      _reject(seat, problem);
      return;
    }
    // A trick can only go to whoever came second
    final chosen = move.card == SpecialCard.afterYou ? SpecialMove(move.card, target: _runnerUp.name) : move;
    if (_resume == null) {
      _use(seat, chosen);
      return;
    }
    final extra = switch (move.card) {
      SpecialCard.peephole => Pace.shownHand,
      SpecialCard.afterYou => Pace.trickGiven,
      _ => Duration.zero,
    };
    _goOn(seat, Pace.special + extra, () => _use(seat, chosen));
  }

  bool _isComplete(_Seat seat, SpecialMove move) {
    final target = _seats.where((other) => other != seat && other.name == move.target).firstOrNull;
    final bet = move.bet, into = move.into;
    return switch (move.card) {
      SpecialCard.swap || SpecialCard.peephole => target != null,
      SpecialCard.outOfOrder =>
        target != null && _bannable(seat).contains(target) && bet != null && bet >= 0 && bet <= _handSize,
      SpecialCard.floorChange => bet != null && (bet - seat.bet).abs() == 1 && bet >= 0 && bet <= _handSize,
      SpecialCard.joker => seat.hand.contains(move.from) && into != null && into.value >= 1 && into.value <= 10,
      _ => true,
    };
  }

  // Everyone sees the card; what it changes follows, to be applied once they have
  void _use(_Seat seat, SpecialMove move) {
    seat
      ..usedInSet = _setIndex
      ..specials = [
        for (final held in seat.specials) held.card == move.card ? held.withWait(move.card.load) : held,
      ];
    if (move.card == SpecialCard.newBriscola) {
      _briscola = _stock.removeAt(max(0, _stock.indexWhere((card) => card.seed != _briscola!.seed)));
    }
    _emit('SPECIAL_CARD_USED', {
      'nickname': seat.name,
      'card': move.card.name,
      if (move.target != null) 'target': move.target,
      if (move.bet != null) 'bet': move.bet,
      if (move.card == SpecialCard.newBriscola) 'briscola': _briscola!.seed.name,
      if (move.into != null && !seat.isBot) 'into': move.into!.toJson(),
    });
    final target = _seats.where((other) => other.name == move.target).firstOrNull;
    switch (move.card) {
      case SpecialCard.doubleRide || SpecialCard.brake:
        seat.effect = move.card;
      case SpecialCard.swap:
        final mine = seat.hand;
        seat.hand = target!.hand;
        target.hand = mine;
        if (!seat.isBot || !target.isBot) _emitHand();
      case SpecialCard.peephole:
        _emit('SHOWN_HAND', {'nickname': target!.name, 'cards': target.hand.map((card) => card.toJson()).toList()});
      case SpecialCard.newBriscola:
        _emitBriscola();
      case SpecialCard.outOfOrder:
        target!.banned = move.bet;
      case SpecialCard.joker:
        final into = CardGame(move.into!.seed, move.into!.value, wild: true);
        seat.hand[seat.hand.indexOf(move.from!)] = into;
        if (!seat.isBot) _emitHand();
      case SpecialCard.floorChange:
        seat.bet = move.bet!;
      case SpecialCard.stairs:
        _free = seat;
      case SpecialCard.afterYou:
        seat.tricks--;
        target!.tricks++;
        _givenTo = target;
    }
  }

  List<_Seat> _others(_Seat seat) => _seats.where((other) => other != seat).toList();

  List<_Seat> _bannable(_Seat seat) => _others(seat).where((other) => !other.hasBet && other.banned == null).toList();

  void _emitSpecials() {
    _emit('SPECIAL_CARDS_UPDATE', {
      'cards': [
        for (final held in _seats.first.specials) {'card': held.card.name, 'wait': held.wait},
      ],
      'charged': {for (final seat in _seats) seat.name: seat.specials.where((held) => held.isCharged).length},
      'counts': {for (final seat in _seats) seat.name: seat.specials.length},
    });
  }

  ///// Helpers /////

  void _deal() {
    final deck = [
      for (final seed in Seed.values)
        for (var value = 1; value <= 10; value++) CardGame(seed, value),
    ]..shuffle(_random);
    for (final seat in _seats) {
      seat.hand = deck.sublist(0, _handSize);
      deck.removeRange(0, _handSize);
    }
    _briscola = deck.isNotEmpty && !_isPeakSet ? deck.removeAt(0) : null;
    _stock = deck;
  }

  void _emitHandAndBriscola() {
    _emitHand();
    _emitBriscola();
  }

  void _emitHand() => _emit('HAND_UPDATE', {'cards': _seats.first.hand.map((card) => card.toJson()).toList()});

  void _emitBriscola() => _emit('BRISCOLA_UPDATE', {if (_briscola != null) 'briscolaCard': _briscola!.toJson()});

  // The order rotates so that [first] acts first, keeping the seating order
  void _rotateTo(_Seat first) {
    final start = _order.indexOf(first);
    _order = [..._order.sublist(start), ..._order.sublist(0, start)];
  }

  void _reject(_Seat seat, String text) {
    if (!seat.isBot) _emit('TEXT_MESSAGE', {'text': text});
  }

  List<String> _names(List<_Seat> seats) => seats.map((s) => s.name).toList();

  // Delivered after the current call returns, in order, like messages from a socket
  void _emit(String type, Map<String, dynamic> executable) {
    final json = jsonEncode({'messageType': type, 'executable': executable});
    scheduleMicrotask(() => onMessage(json));
  }
}

class _Seat {
  _Seat(this.name, {required this.isBot, required Iterable<SpecialCard> specials})
      : specials = [for (final card in specials) HeldSpecial(card)];

  final String name;
  final bool isBot;
  List<CardGame> hand = [];
  int bet = 0;
  bool hasBet = false;
  int tricks = 0;
  int score = 0;
  PlayerState state = PlayerState.IDLE;

  List<HeldSpecial> specials;

  // The set in which a special card was last used: no more than one per set
  int? usedInSet;

  // Acting on the points of this set, and the number an opponent has forbidden
  SpecialCard? effect;
  int? banned;

  void startSet() {
    bet = 0;
    hasBet = false;
    tricks = 0;
    effect = null;
    banned = null;
  }
}
