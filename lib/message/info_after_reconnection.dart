import '../state/app_controller.dart';
import '../model/card_game.dart';
import '../model/special_card.dart';
import 'executable_in_client.dart';

/// Table state for a player who reconnected to a match in progress.
class InfoAfterReconnection implements ExecutableInClient {
  final int set;
  final int round;
  final int setsPlayed;
  final int maxHandSize;
  final Map<String, int> scores;
  final Map<String, int> bets;

  /// How many players, in play order, have bet: a bet of 0 looks like none.
  final int betsPlaced;
  final Map<String, int> roundsWon;

  /// Cards on the table in the current trick, in play order.
  final Map<String, CardGame> playedCards;

  /// What the special cards used in this set have left behind; null in a match without them.
  final SpecialInfo? special;

  InfoAfterReconnection.fromJson(Map<String, dynamic> json)
      : set = json['set'] as int? ?? 1,
        round = json['round'] as int? ?? 0,
        setsPlayed = json['setsPlayed'] as int? ?? 0,
        maxHandSize = json['maxHandSize'] as int? ?? 10,
        scores = intMap(json['scores']),
        bets = intMap(json['bets']),
        betsPlaced = json['betsPlaced'] as int? ?? 0,
        roundsWon = intMap(json['roundsWon']),
        playedCards = (json['playedCards'] as Map<String, dynamic>? ?? const {})
            .map((key, value) => MapEntry(key, CardGame.fromJson(value as Map<String, dynamic>))),
        special = json['special'] == null ? null : SpecialInfo.fromJson(json['special'] as Map<String, dynamic>);

  @override
  void execute(AppController app) => app.match.handleInfoAfterReconnection(this);
}

class SpecialInfo {
  /// This player has already used a special card in this set.
  final bool usedInHand;

  /// Double ride or emergency brake, by nickname.
  final Map<String, SpecialCard> effects;

  /// The number a player may not bet, by nickname.
  final Map<String, int> bannedBets;

  /// Who may play any card in this trick.
  final String? freePlayer;

  SpecialInfo.fromJson(Map<String, dynamic> json)
      : usedInHand = json['usedInHand'] as bool? ?? false,
        effects = (json['effects'] as Map<String, dynamic>? ?? const {})
            .map((nickname, card) => MapEntry(nickname, SpecialCard.values.byName(card as String))),
        bannedBets = intMap(json['bannedBets']),
        freePlayer = json['freePlayer'] as String?;
}
