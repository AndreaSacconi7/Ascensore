import 'package:ascensore_client/model/card_game.dart';

import 'player.dart';
import 'special_card.dart';

/// The local player: the only one whose hand the client knows.
class MySelfPlayer extends Player {
  /// Replaced, never mutated in place, so selectors comparing lists see every change.
  List<CardGame> handCards = const [];

  /// The special cards brought to the match, replaced like [handCards].
  List<HeldSpecial> specials = const [];

  /// Position in the match of the last set in which one was used: no more than one per set.
  int? specialUsedInSet;

  MySelfPlayer(super.nickname);

  void removeCardFromHand(CardGame card) {
    handCards = handCards.where((c) => c != card).toList();
  }
}
