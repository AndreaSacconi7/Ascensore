import 'card_game.dart';
import 'game_rules.dart';
import 'player_state.dart';
import 'special_card.dart';

/// The moments of a hand in which a player may use a special card.
enum SpecialMoment { beforeBets, betting, playing, trickWon }

/// A special card with the choices it asks for.
class SpecialMove {
  final SpecialCard card;

  /// The opponent it is played on.
  final String? target;

  /// The number forbidden to [target], or the player's own new bet.
  final int? bet;

  /// The card of the hand a joker transforms, and what it becomes.
  final CardGame? from;
  final CardGame? into;

  const SpecialMove(this.card, {this.target, this.bet, this.from, this.into});

  SpecialMove.fromJson(Map<String, dynamic> json)
      : card = SpecialCard.values.byName(json['card'] as String),
        target = json['target'] as String?,
        bet = json['bet'] as int?,
        from = _card(json['from']),
        into = _card(json['into']);

  Map<String, dynamic> toJson() => {
        'card': card.name,
        if (target != null) 'target': target,
        if (bet != null) 'bet': bet,
        if (from != null) 'from': from!.toJson(),
        if (into != null) 'into': into!.toJson(),
      };

  static CardGame? _card(dynamic json) => json == null ? null : CardGame.fromJson(json as Map<String, dynamic>);
}

/// Rules of the special cards, checked by the client for immediate feedback and by the match, which has the final word.
class SpecialRules {
  SpecialRules._();

  /// The moment a player's state stands for, if special cards can be used in it.
  static SpecialMoment? momentOf(PlayerState state) => switch (state) {
        PlayerState.SPECIAL => SpecialMoment.beforeBets,
        PlayerState.BET => SpecialMoment.betting,
        PlayerState.PUT => SpecialMoment.playing,
        PlayerState.GIVE => SpecialMoment.trickWon,
        PlayerState.IDLE || PlayerState.WAIT || PlayerState.EXIT => null,
      };

  /// Why [held] cannot be used now, in words for the player; null if it can.
  ///
  /// [handSize] is the number of cards dealt in this hand, [isPeakSet] the one with the most. [canBan] says that some
  /// opponent has yet to bet and has no forbidden number; [mustFollow] that a card of the hand is blocked by the lead
  /// seed.
  static String? whyNot(
    HeldSpecial held, {
    required SpecialMoment? moment,
    required bool usedInHand,
    required int handSize,
    required bool isPeakSet,
    required bool isFirstTrick,
    required bool canBan,
    required bool mustFollow,
  }) {
    if (!held.isCharged) {
      return 'Si ricarica: ${held.wait == 1 ? 'manca 1 piano' : 'mancano ${held.wait} piani'}. Ogni mano ne vale 1, '
          'oppure 2 se centri la scommessa.';
    }
    if (usedInHand) return 'Una sola carta speciale per mano: riprova alla prossima.';
    final early = moment == SpecialMoment.beforeBets || moment == SpecialMoment.betting;
    final allowed = switch (held.card) {
      SpecialCard.doubleRide || SpecialCard.brake || SpecialCard.peephole => early,
      SpecialCard.swap => moment == SpecialMoment.beforeBets,
      SpecialCard.newBriscola => moment == SpecialMoment.beforeBets && !isPeakSet,
      SpecialCard.outOfOrder => early && handSize >= 2 && canBan,
      SpecialCard.joker => moment == SpecialMoment.playing,
      SpecialCard.floorChange => moment == SpecialMoment.playing && isFirstTrick,
      SpecialCard.stairs => moment == SpecialMoment.playing && mustFollow,
      SpecialCard.afterYou => moment == SpecialMoment.trickWon,
    };
    return allowed ? null : 'Si usa ${held.card.when}.';
  }

  /// Points for one hand, with the card still acting on it.
  static int setScore(int bet, int tricksWon, SpecialCard? effect) {
    final points = GameRules.setScore(bet, tricksWon);
    return switch (effect) {
      SpecialCard.doubleRide => 2 * points,
      SpecialCard.brake when points < 0 => 0,
      _ => points,
    };
  }
}
