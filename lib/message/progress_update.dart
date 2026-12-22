import '../model/load.dart';
import '../model/special_card.dart';
import '../state/app_controller.dart';
import 'executable_in_client.dart';

/// Everything the player has won, as the server has it: after the login, when it changes, and as the answer to each
/// request.
class ProgressUpdate extends AccountMessage {
  final int trophies;
  final int coins;
  final List<SpecialCard> owned;
  final List<SpecialCard> deck;

  /// The time left is null on the ground floor.
  final List<({int id, LoadKind kind, Duration? timeLeft})> loads;

  /// Floors of the building whose gift was taken.
  final Set<int> claimed;

  final List<SpecialCard> shopCards;
  final Duration shopTimeLeft;

  /// The answer to a request of this player.
  final bool isAnswer;

  /// What the request brought, if anything.
  final Gained? gained;

  /// Why the request was refused, in words for the player; null if it was not.
  final String? error;

  ProgressUpdate.fromJson(Map<String, dynamic> json)
      : trophies = json['trophies'] as int,
        coins = json['coins'] as int,
        owned = specialCardsNamed(json['owned']),
        deck = specialCardsNamed(json['deck']),
        loads = [
          for (final load in (json['loads'] as List).cast<Map<String, dynamic>>())
            if (LoadKind.values.asNameMap()[load['kind']] case final kind?)
              (
                id: load['id'] as int,
                kind: kind,
                timeLeft: load['millisLeft'] == null ? null : Duration(milliseconds: load['millisLeft'] as int),
              ),
        ],
        claimed = (json['claimed'] as List).cast<int>().toSet(),
        shopCards = specialCardsNamed(json['shopCards']),
        shopTimeLeft = Duration(milliseconds: json['shopMillisLeft'] as int),
        isAnswer = json['isAnswer'] as bool? ?? false,
        gained = json['gained'] == null ? null : _gained(json['gained'] as Map<String, dynamic>),
        error = json['error'] as String?;

  static Gained _gained(Map<String, dynamic> json) => (
        cards: [
          for (final gained in (json['cards'] as List).cast<Map<String, dynamic>>())
            if (SpecialCard.values.asNameMap()[gained['card']] case final card?)
              (card: card, twinCoins: gained['twinCoins'] as int),
        ],
        coins: json['coins'] as int,
        load: LoadKind.values.asNameMap()[json['load']],
      );

  @override
  void execute(AppController app) => app.progress.handleProgressUpdate(this);
}
