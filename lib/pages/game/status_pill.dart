import 'package:flutter/material.dart';

import '../../model/game.dart';
import '../../model/player.dart';
import '../../model/player_state.dart';
import '../../ui/theme.dart';

/// One line that always says what is happening: whose turn it is, or who took the trick. Yellow when it is about you.
class StatusPill extends StatelessWidget {
  final Game game;
  final Player me;

  /// A card is lifted from the hand, one more tap plays it.
  final bool cardLifted;

  const StatusPill({super.key, required this.game, required this.me, this.cardLifted = false});

  static const height = 34.0;

  @override
  Widget build(BuildContext context) {
    final (text, mine) = _describe();
    if (text == null) return const SizedBox(height: height);
    return Container(
      height: height,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      decoration: BoxDecoration(
        color: mine ? AppColors.gold : AppColors.ink,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.ink, width: 3),
      ),
      child: Semantics(
        liveRegion: true,
        child: Center(
          widthFactor: 1,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(text, style: AppText.show(17, color: mine ? AppColors.ink : Colors.white)),
          ),
        ),
      ),
    );
  }

  (String?, bool) _describe() {
    if (me.playerState == PlayerState.GIVE && me.roundsWon > me.bet) return ('Presa di troppo: la cedi?', true);
    final winner = game.trickWinner;
    if (winner != null) {
      return winner == me.nickname ? ('Presa tua!', true) : ('Presa di $winner', false);
    }
    if (me.playerState == PlayerState.BET) return ('Tocca a te: scommetti', true);
    if (me.playerState == PlayerState.PUT) {
      return (cardLifted ? 'Tocca ancora per giocarla' : 'Tocca a te: gioca una carta', true);
    }
    for (final p in game.players) {
      if (p.playerState == PlayerState.BET) return ('${p.nickname} sta scommettendo…', false);
      if (p.playerState == PlayerState.PUT) return ('Tocca a ${p.nickname}…', false);
    }
    return (null, false);
  }
}
