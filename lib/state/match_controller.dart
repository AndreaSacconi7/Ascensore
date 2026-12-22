import 'package:flutter/foundation.dart';

import '../command/command.dart';
import '../message/briscola_update.dart';
import '../message/end_game.dart';
import '../message/end_round_update.dart';
import '../message/end_set_update.dart';
import '../message/hand_update.dart';
import '../message/info_after_reconnection.dart';
import '../message/join_game_response.dart';
import '../message/match_rewards.dart';
import '../message/played_card_update.dart';
import '../message/player_exit_game.dart';
import '../message/player_state_update.dart';
import '../message/setted_bet_update.dart';
import '../message/shown_hand.dart';
import '../message/special_card_used.dart';
import '../message/special_cards_update.dart';
import '../message/starting_game.dart';
import '../message/text_message.dart';
import '../message/waiting_room_update.dart';
import '../model/card_game.dart';
import '../model/game.dart';
import '../model/game_rules.dart';
import '../model/my_self_player.dart';
import '../model/player.dart';
import '../model/player_state.dart';
import '../model/set_result_animation_state.dart';
import '../model/special_card.dart';
import '../model/special_rules.dart';
import '../model/waiting_room.dart';
import '../offline/local_match.dart';
import 'message_inbox.dart';
import 'pace.dart';

/// Where the player is with the match.
enum MatchPhase {
  /// No match: the menu (or the login page for a guest).
  none,

  /// In matchmaking, waiting for the match to fill up.
  waiting,

  /// At the table (or reconnecting to it).
  playing,

  /// The match ended: the final standing.
  over,
}

/// The match on screen: matchmaking, the table, the player's moves and what the server says about them.
///
/// Online matches talk to the server through [sendToServer]; offline matches to a [LocalMatch] on the
/// device, which answers with the same messages, so the handlers below serve both. Only online matches bring
/// something, and the server says what; offline ones are for practice.
class MatchController extends ChangeNotifier {
  MatchController({
    required MessageInbox inbox,
    required void Function(String command) sendToServer,
    required String? Function() nickname,
    required this.trickDisplayTime,
    required this.setResultDisplayTime,
    this.specialDisplayTime = Pace.special,
  })  : _inbox = inbox,
        _sendToServer = sendToServer,
        _nickname = nickname;

  final MessageInbox _inbox;
  final void Function(String command) _sendToServer;

  /// How long a finished trick, the results of a set and a special card being used stay on screen before the match
  /// goes on.
  final Duration trickDisplayTime;
  final Duration setResultDisplayTime;
  final Duration specialDisplayTime;

  // The player's public nickname, if signed in
  final String? Function() _nickname;

  MatchPhase phase = MatchPhase.none;

  /// This player at the table; null before the match starts.
  MySelfPlayer? me;
  Game? game;

  /// Who is waiting in your match before it starts; null outside matchmaking.
  WaitingRoom? waitingRoom;

  SetResultAnimationState lastSetResult = SetResultAnimationState.none;

  /// Points each player gained or lost in the set that just ended, shown with [lastSetResult].
  Map<String, int> lastSetDeltas = const {};

  /// Coins just won with an exact bet in an online match, shown with [lastSetResult].
  int lastSetCoins = 0;

  /// What the online match that just ended brought; null until the server says, and for an offline one.
  MatchRewards? rewards;

  /// The special card someone is using, shown to everyone before it takes effect.
  SpecialCardUsed? specialInUse;

  /// An opponent's hand, seen through the peephole until [closeShownHand].
  ShownHand? shownHand;

  // How long the finished trick still has to be seen, if a special card has already kept it on the table
  Duration? _trickTimeLeft;

  /// One-off message for the player (a rejected move, a player leaving); cleared when shown.
  String? notice;

  /// Match size the player picked last (2 to 4), also used by "play again".
  int matchSize = 2;

  /// Computer opponents chosen last for an offline match (1 to 3).
  int offlineBots = 1;

  // Special cards brought to the last match, online or offline; null without them
  List<SpecialCard>? _deck;

  static const botNames = ['Gino', 'Pina', 'Tonio', 'Rita'];

  // The offline match in progress, if any: commands go to it instead of the server
  LocalMatch? _offline;
  Set<String> _offlineBotNames = const {};
  bool _lastMatchOffline = false;

  bool get isOffline => _offline != null;

  // ------------------------------------------------------------------
  // Player actions
  // ------------------------------------------------------------------

  /// Enters matchmaking for a match of [players] (the last chosen size if omitted), with a [deck] in the mode with
  /// special cards. The server checks that they are the player's.
  void joinGame({int? players, List<SpecialCard>? deck}) {
    _lastMatchOffline = false;
    _deck = deck;
    matchSize = players ?? matchSize;
    final nickname = _nickname();
    waitingRoom = WaitingRoom(playersPerMatch: matchSize, players: [if (nickname != null) nickname]);
    phase = MatchPhase.waiting;
    notifyListeners();
    _send(Command.joinGame(matchSize, deck: deck).toJson());
  }

  /// Starts a match against [bots] computer opponents on this device: no server, and no account needed. With a [deck]
  /// everyone has special cards, the bots too.
  void playOffline({int? bots, List<SpecialCard>? deck}) {
    offlineBots = (bots ?? offlineBots).clamp(1, 3);
    _deck = deck;
    _lastMatchOffline = true;
    reset();
    final human = _nickname() ?? 'Tu';
    final names = botNames.where((name) => name != human).take(offlineBots).toList();
    _offlineBotNames = names.toSet();
    late final LocalMatch match;
    match = LocalMatch(
      human: human,
      botNames: names,
      deck: deck,
      // Messages from a match that has since been closed are dropped
      onMessage: (json) {
        if (identical(_offline, match)) _inbox.add(json);
      },
    );
    _offline = match;
    phase = MatchPhase.playing;
    notifyListeners();
    match.start();
  }

  /// Another match like the one just finished: online with the same size, or offline with the same bots; with the same
  /// special cards.
  void playAgain() {
    if (_lastMatchOffline) {
      playOffline(deck: _deck);
    } else {
      backToMenu();
      joinGame(deck: _deck);
    }
  }

  /// Leaves matchmaking, or the match in progress for good, and goes back to the menu.
  void leaveGame() {
    final leftMatch = game != null;
    _send(Command.leaveGame().toJson());
    backToMenu();
    if (leftMatch) {
      notice = 'Hai abbandonato la partita.';
      notifyListeners();
    }
  }

  /// State changes only when the server confirms with SETTED_BET.
  void setBet(int bet) => _send(Command.setBet(bet).toJson());

  /// The card leaves the hand only when the server confirms with PLAYED_CARD.
  void putCard(CardGame card) => _send(Command.putCard(card).toJson());

  /// Takes effect when the match answers with SPECIAL_CARD_USED.
  void useSpecialCard(SpecialMove move) => _send(Command.useSpecialCard(move).toJson());

  /// Asked for a special card, the player does without.
  void passSpecialCard() => _send(Command.pass().toJson());

  void closeShownHand() {
    if (shownHand == null) return;
    shownHand = null;
    _offline?.handSeen();
    notifyListeners();
  }

  /// Why one of the player's special cards cannot be used now; null if it can.
  String? whyNotSpecial(HeldSpecial held) {
    final game = this.game!, me = this.me!;
    return SpecialRules.whyNot(
      held,
      moment: SpecialRules.momentOf(me.playerState),
      usedInHand: me.specialUsedInSet == game.setNumber,
      handSize: game.set,
      isPeakSet: game.isPeakSet,
      isFirstTrick: game.round == 0,
      canBan: bannableOpponents.isNotEmpty,
      mustFollow: game.freePlayer != me && GameRules.mustFollow(leadCard: leadCard, hand: me.handCards),
    );
  }

  /// Opponents who have yet to bet, with no number forbidden to them.
  List<Player> get bannableOpponents => [
        for (final player in game!.players)
          if (player != me && player.playerState != PlayerState.EXIT && !player.hasBet && player.bannedBet == null)
            player,
      ];

  /// The card that leads the trick, unless it is up to you.
  CardGame? get leadCard {
    final leader = game?.playerOrder.firstOrNull;
    return leader == me ? null : leader?.playedCard;
  }

  /// The player has seen the results of the set: on to the next one without waiting any longer.
  void skipSetResult() {
    if (lastSetResult == SetResultAnimationState.none) return;
    _inbox.resume();
    _offline?.resultSeen();
  }

  void backToMenu() {
    reset();
    notifyListeners();
  }

  /// Shows a one-off message to the player.
  void showNotice(String text) {
    notice = text;
    notifyListeners();
  }

  /// Returns the pending notice and clears it.
  String? consumeNotice() {
    final pending = notice;
    notice = null;
    return pending;
  }

  /// Forgets the match: stops an offline one, drops queued messages and any pause, clears the table.
  void reset() {
    _offline?.dispose();
    _offline = null;
    _inbox.clear();
    _clearTable();
    notice = null;
    waitingRoom = null;
    phase = MatchPhase.none;
  }

  // Game commands go to the offline match when one is in progress, otherwise to the server
  void _send(String command) {
    final offline = _offline;
    if (offline != null) {
      offline.receive(command);
    } else {
      _sendToServer(command);
    }
  }

  // Safe inside a message handler: never touches the inbox, which may hold the messages that follow
  void _clearTable() {
    game = null;
    me = null;
    lastSetResult = SetResultAnimationState.none;
    lastSetCoins = 0;
    specialInUse = null;
    shownHand = null;
    _trickTimeLeft = null;
  }

  // ------------------------------------------------------------------
  // Server messages (applied by the inbox, in order)
  // ------------------------------------------------------------------

  /// The server identified the player on a new connection: back to the match in progress, whose state
  /// follows, or out of it if it ended while the player was away.
  void handleLoggedIn({required bool inMatch}) {
    if (phase == MatchPhase.over && !inMatch) return;
    final wasPlaying = phase == MatchPhase.playing && game != null;
    _clearTable();
    waitingRoom = null;
    if (inMatch) {
      // STARTING_GAME and the table state follow
      phase = MatchPhase.playing;
    } else {
      if (wasPlaying) notice = 'La partita è terminata mentre eri disconnesso.';
      phase = MatchPhase.none;
    }
    notifyListeners();
  }

  void handleJoinGameResponse(JoinGameResponse response) {
    if (!response.isJoined) {
      notice = 'Impossibile entrare in partita, riprova.';
      waitingRoom = null;
      phase = MatchPhase.none;
    } else if (_deck != null && !response.isSpecial) {
      // A server from before the special cards has put the player among those waiting for a classic match
      _send(Command.leaveGame().toJson());
      notice = 'La modalità Speciale online non è ancora disponibile.';
      waitingRoom = null;
      phase = MatchPhase.none;
    } else {
      matchSize = response.playersPerMatch;
    }
    notifyListeners();
  }

  void handleWaitingRoomUpdate(WaitingRoomUpdate update) {
    // Late updates after the match started (or after leaving) are ignored
    if (game != null || phase != MatchPhase.waiting) return;
    waitingRoom = WaitingRoom(playersPerMatch: update.playersPerMatch, players: update.players);
    notifyListeners();
  }

  void handleStartingGame(StartingGame message) {
    final me = MySelfPlayer(_nickname() ?? 'Tu');
    final players = message.connectedPlayers
        .map((nickname) =>
            nickname == me.nickname ? me : (Player(nickname)..isBot = _offlineBotNames.contains(nickname)))
        .toList();
    this.me = me;
    game = Game(players, maxHandSize: message.maxHandSize);
    rewards = null;
    waitingRoom = null;
    phase = MatchPhase.playing;
    notifyListeners();
  }

  void handleHandUpdate(HandUpdate message) {
    me?.handCards = List.unmodifiable(message.handCards);
    notifyListeners();
  }

  void handleBriscolaUpdate(BriscolaUpdate message) {
    game?.briscola = message.briscolaCard;
    notifyListeners();
  }

  void handlePlayerStateUpdate(PlayerStateUpdate message) {
    final player = game?.playerNamed(message.nickname);
    if (player == null) return;
    // The time to give the trick away has passed on the table: no need to show it any longer
    if (player.playerState == PlayerState.GIVE) _trickTimeLeft = Duration.zero;
    player.playerState = message.playerState;
    final onTurn = message.playerState == PlayerState.BET || message.playerState == PlayerState.PUT;
    if (onTurn && message.turnLeft > Duration.zero) {
      player
        ..turnDeadline = message.receivedAt.add(message.turnLeft)
        ..turnLength = message.turnLength;
    } else {
      player
        ..turnDeadline = null
        ..turnLength = null;
    }
    notifyListeners();
  }

  void handleSettedBet(SettedBetUpdate message) {
    game?.playerNamed(message.nickname)
      ?..bet = message.bet
      ..hasBet = true;
    notifyListeners();
  }

  void handlePlayedCard(PlayedCardUpdate message) {
    final player = game?.playerNamed(message.nickname);
    if (player == null) return;
    player.playedCard = message.playedCard;
    if (player == me) {
      me!.removeCardFromHand(message.playedCard);
    }
    game!.freePlayer = null;
    _markTrickWinner();
    notifyListeners();
  }

  // Once everyone has played, the trick goes to its winner, highlighted while it stays on the table.
  // END_ROUND confirms it; the last trick of a set is only followed by END_SET, which does not say.
  void _markTrickWinner() {
    final game = this.game!;
    if (_inPlay.isEmpty || _inPlay.any((p) => p.playedCard == null)) return;
    final winner = _trickWinner();
    game.trickWinner = winner.nickname;
    winner.roundsWon++;
  }

  Iterable<Player> get _inPlay => game!.playerOrder.where((p) => p.playerState != PlayerState.EXIT);

  // Who takes the trick on the table, once everyone has played
  Player _trickWinner() {
    final trick = _inPlay.map((p) => p.playedCard!).toList();
    return _inPlay.elementAt(GameRules.trickWinnerIndex(trick, game!.briscola?.seed));
  }

  void handleEndRoundUpdate(EndRoundUpdate message) {
    final game = this.game;
    if (game == null) return;
    message.nextPlayerOrderAndTaken.forEach((nickname, taken) {
      game.playerNamed(nickname)?.roundsWon = taken;
    });
    game.playerOrder = game.playersInOrder(message.nextPlayerOrderAndTaken.keys);
    game.round = message.nextRoundNumber;
    // The winner leads the next trick, so comes first
    game.trickWinner = message.nextPlayerOrderAndTaken.keys.firstOrNull;
    notifyListeners();

    // Keep the finished trick on the table for a moment
    final time = _trickTimeLeft ?? trickDisplayTime;
    _trickTimeLeft = null;
    _inbox.pause(time, () {
      for (final p in game.players) {
        p.playedCard = null;
      }
      game.trickWinner = null;
      notifyListeners();
    });
  }

  void handleEndSetUpdate(EndSetUpdate message) {
    final game = this.game;
    final me = this.me;
    if (game == null || me == null) return;

    lastSetDeltas = {
      for (final MapEntry(key: nickname, value: score) in message.nextPlayerOrderAndScore.entries)
        if (game.playerNamed(nickname) case final player?) nickname: score - player.score,
    };
    final myDelta = lastSetDeltas[me.nickname];
    if (myDelta != null) {
      // An exact bet always gains points; a missed one loses them, or nothing with the emergency brake
      lastSetResult = myDelta > 0 ? SetResultAnimationState.win : SetResultAnimationState.loss;
    }
    lastSetCoins = message.coins[me.nickname] ?? 0;
    _trickTimeLeft = null;
    message.nextPlayerOrderAndScore.forEach((nickname, score) {
      game.playerNamed(nickname)?.score = score;
    });
    game.playerOrder = game.playersInOrder(message.nextPlayerOrderAndScore.keys);
    game.set = message.nextSetNumber;
    game.setsPlayed = message.setsPlayed ?? game.setsPlayed + 1;
    game.round = 0;
    notifyListeners();

    // Show the last trick and the set result, then clear the table for the next deal
    _inbox.pause(setResultDisplayTime, () {
      for (final p in game.players) {
        p
          ..playedCard = null
          ..bet = 0
          ..hasBet = false
          ..roundsWon = 0
          ..effect = null
          ..bannedBet = null;
      }
      game.trickWinner = null;
      lastSetResult = SetResultAnimationState.none;
      lastSetCoins = 0;
      notifyListeners();
    });
  }

  void handleEndGame(EndGame message) {
    final game = this.game, me = this.me;
    if (game == null || me == null || phase == MatchPhase.over) return;
    message.gameResult.forEach((nickname, score) {
      game.playerNamed(nickname)?.score = score;
    });
    // The server's order: it is the one the rewards follow
    game.standing = game.playersInOrder(message.gameResult.keys);
    phase = MatchPhase.over;
    notifyListeners();
  }

  void handleMatchRewards(MatchRewards message) {
    // The player may have already gone back to the menu
    if (phase != MatchPhase.over || isOffline) return;
    rewards = message;
    notifyListeners();
  }

  ///// Special cards /////

  void handleSpecialCardsUpdate(SpecialCardsUpdate message) {
    final game = this.game, me = this.me;
    if (game == null || me == null) return;
    game.specialCards = true;
    final before = {for (final held in me.specials) held.card: held};
    me.specials = [
      for (final MapEntry(key: card, value: wait) in message.waits.entries)
        before[card]?.withWait(wait) ?? HeldSpecial(card, wait: wait),
    ];
    for (final player in game.players) {
      player
        ..specialsCharged = message.charged[player.nickname] ?? 0
        ..specialCount = message.counts[player.nickname] ?? 0;
    }
    notifyListeners();
  }

  /// Everyone looks at the card first; then it takes effect, and the messages that follow are applied.
  void handleSpecialCardUsed(SpecialCardUsed message) {
    final game = this.game, me = this.me;
    final player = game?.playerNamed(message.nickname);
    if (game == null || me == null || player == null) return;
    specialInUse = message;
    notifyListeners();

    _inbox.pause(specialDisplayTime, () {
      specialInUse = null;
      player.specialsCharged--;
      if (player == me) {
        me
          ..specialUsedInSet = game.setNumber
          ..specials = [
            for (final held in me.specials) held.card == message.card ? held.withWait(message.card.load) : held,
          ];
      }
      final target = message.target == null ? null : game.playerNamed(message.target!);
      switch (message.card) {
        case SpecialCard.doubleRide || SpecialCard.brake:
          player.effect = message.card;
        case SpecialCard.outOfOrder:
          target?.bannedBet = message.bet;
        case SpecialCard.floorChange:
          player.bet = message.bet ?? player.bet;
        case SpecialCard.stairs:
          game.freePlayer = player;
        case SpecialCard.afterYou:
          player.roundsWon--;
          target?.roundsWon++;
          game.trickWinner = target?.nickname;
          _trickTimeLeft = Pace.trickGiven;
        case SpecialCard.swap || SpecialCard.newBriscola || SpecialCard.joker || SpecialCard.peephole:
          break;
      }
      notifyListeners();
    });
  }

  void handleShownHand(ShownHand message) {
    if (game == null) return;
    shownHand = message;
    notifyListeners();
  }

  /// The player is out for good: the server has taken their card off the table and out of the turn order.
  /// If it is you, the server took you out after too many turns ran out.
  void handlePlayerExitGame(PlayerExitGame message) {
    final game = this.game;
    final player = game?.playerNamed(message.nickname);
    if (game == null || player == null) return;
    if (player == me) {
      _clearTable();
      phase = MatchPhase.none;
      notice = 'Sei stato tolto dalla partita: il tuo tempo è scaduto troppe volte.';
      notifyListeners();
      return;
    }
    player
      ..playerState = PlayerState.EXIT
      ..playedCard = null;
    game.playerOrder = game.playerOrder.where((p) => p != player).toList();
    if (game.trickWinner == player.nickname) game.trickWinner = null;
    notice = '${message.nickname} ha abbandonato la partita.';
    notifyListeners();
  }

  void handleTextMessage(TextMessage message) {
    notice = message.text;
    notifyListeners();
  }

  void handleInfoAfterReconnection(InfoAfterReconnection message) {
    final game = this.game;
    if (game == null) return;
    game
      ..set = message.set
      ..round = message.round
      ..setsPlayed = message.setsPlayed
      ..maxHandSize = message.maxHandSize;
    // A bet of 0 looks like no bet: once cards are being played, everyone has bet
    final bettingOver = message.round > 0 || message.playedCards.isNotEmpty;
    final special = message.special;
    for (final p in game.players) {
      final bet = message.bets[p.nickname] ?? 0;
      p
        ..score = message.scores[p.nickname] ?? p.score
        ..bet = bet
        ..hasBet = bettingOver || bet > 0 || game.playerOrder.indexOf(p) < message.betsPlaced
        ..roundsWon = message.roundsWon[p.nickname] ?? 0
        ..playedCard = message.playedCards[p.nickname]
        ..effect = special?.effects[p.nickname]
        ..bannedBet = special?.bannedBets[p.nickname];
    }
    game.freePlayer = special?.freePlayer == null ? null : game.playerNamed(special!.freePlayer!);
    if (special != null && special.usedInHand) me?.specialUsedInSet = game.setNumber;
    // A complete trick, whose winner is deciding whether to give it away
    if (message.playedCards.length == game.players.length) game.trickWinner = _trickWinner().nickname;
    notifyListeners();
  }

  @override
  void dispose() {
    _offline?.dispose();
    super.dispose();
  }
}
