import '../model/card_game.dart';
import '../model/seed.dart';
import '../model/special_card.dart';
import '../state/app_controller.dart';
import 'executable_in_client.dart';

/// Someone uses a special card. Its effects on hands and briscola follow in their own messages.
class SpecialCardUsed implements ExecutableInClient {
  final String nickname;
  final SpecialCard card;

  /// The opponent it is played on, for the cards that have one.
  final String? target;

  /// The number forbidden to [target], or the new bet of [nickname].
  final int? bet;

  /// The seed of a new briscola.
  final Seed? briscola;

  /// What a joker has become: told only to whoever used it.
  final CardGame? into;

  SpecialCardUsed.fromJson(Map<String, dynamic> json)
      : nickname = json['nickname'] as String,
        card = SpecialCard.values.byName(json['card'] as String),
        target = json['target'] as String?,
        bet = json['bet'] as int?,
        briscola = Seed.values.asNameMap()[json['briscola']],
        into = json['into'] == null ? null : CardGame.fromJson(json['into'] as Map<String, dynamic>);

  @override
  void execute(AppController app) => app.match.handleSpecialCardUsed(this);
}
