import '../model/card_game.dart';
import '../state/app_controller.dart';
import 'executable_in_client.dart';

/// The hand of an opponent, seen through the peephole.
class ShownHand implements ExecutableInClient {
  final String nickname;
  final List<CardGame> cards;

  ShownHand.fromJson(Map<String, dynamic> json)
      : nickname = json['nickname'] as String,
        cards = (json['cards'] as List).map((card) => CardGame.fromJson(card as Map<String, dynamic>)).toList();

  @override
  void execute(AppController app) => app.match.handleShownHand(this);
}
