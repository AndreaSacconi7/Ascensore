import 'dart:convert';

import '../model/card_game.dart';
import '../model/load.dart';
import '../model/special_card.dart';
import '../model/special_rules.dart';

/// Client-to-server commands: {"commandType": ..., "executable": {...}}.
/// The server identifies the player by the socket, so commands carry no player name.
class Command {
  final String commandType;
  final Map<String, dynamic> executable;

  const Command._(this.commandType, [this.executable = const {}]);

  /// First command on every socket. [nickname] is only read by the server when the account has none yet.
  factory Command.playerInfoRequest({required String token, String nickname = ''}) =>
      Command._('PLAYER_INFO_REQUEST', {'token': token, 'nickname': nickname});

  /// Enter matchmaking for a match of [players] (2 to 4): with a [deck] of special cards, among those who have one
  /// too; otherwise for a classic one.
  factory Command.joinGame(int players, {List<SpecialCard>? deck}) => Command._('JOIN_GAME_REQUEST', {
        'players': players,
        'mode': deck == null ? 'CLASSIC' : 'SPECIAL',
        if (deck != null) 'specialCards': _names(deck),
      });

  factory Command.leaveGame() => const Command._('LEAVE_GAME_REQUEST');

  factory Command.setBet(int bet) => Command._('SET_BET', {'bet': bet});

  factory Command.putCard(CardGame card) => Command._('PUT_CARD', card.toJson());

  factory Command.useSpecialCard(SpecialMove move) => Command._('USE_SPECIAL_CARD', move.toJson());

  /// No special card this time.
  factory Command.pass() => const Command._('PASS');

  // What the player has won. Each is answered with PROGRESS_UPDATE: the server decides

  factory Command.progressRequest() => const Command._('PROGRESS_REQUEST');

  factory Command.sendUpLoad(int load) => Command._('SEND_UP_LOAD', {'load': load});

  factory Command.openLoad(int load) => Command._('OPEN_LOAD', {'load': load});

  factory Command.buyCard(SpecialCard card) => Command._('BUY_CARD', {'card': card.name});

  factory Command.buyLoad(LoadKind kind) => Command._('BUY_LOAD', {'kind': kind.name});

  /// The gift of a [floor] of the building, from 1.
  factory Command.claimFloor(int floor) => Command._('CLAIM_FLOOR', {'floor': floor});

  factory Command.setDeck(List<SpecialCard> cards) => Command._('SET_DECK', {'cards': _names(cards)});

  /// Answered with LEADERBOARD.
  factory Command.leaderboardRequest() => const Command._('LEADERBOARD_REQUEST');

  factory Command.logout() => const Command._('LOGOUT');

  /// Heartbeat; the server answers with PONG.
  factory Command.ping() => const Command._('PING');

  static List<String> _names(List<SpecialCard> cards) => [for (final card in cards) card.name];

  String toJson() => jsonEncode({'commandType': commandType, 'executable': executable});
}
