import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/player.dart';
import '../../model/player_state.dart';
import '../../model/seed.dart';
import '../../ui/components.dart';
import '../../ui/game_widgets.dart';
import '../../ui/sounds.dart';
import '../../ui/theme.dart';
import 'seating.dart';
import 'special_cards.dart';

/// An opponent: mascot, name, score and bet. The tile turns white on their turn, and the bet pops out as they make it.
class OpponentTile extends StatefulWidget {
  final Player player;
  final Seed mascot;
  final String? trickWinner;

  const OpponentTile({super.key, required this.player, required this.mascot, required this.trickWinner});

  @override
  State<OpponentTile> createState() => _OpponentTileState();
}

class _OpponentTileState extends State<OpponentTile> {
  late bool _hadBet = widget.player.hasBet;
  int _announced = 0;

  @override
  void didUpdateWidget(OpponentTile oldWidget) {
    super.didUpdateWidget(oldWidget);
    // Players are updated in place, so the last state seen is remembered here
    final hasBet = widget.player.hasBet;
    if (hasBet && !_hadBet) {
      context.read<Sounds>().play(Sound.card);
      final announcement = ++_announced;
      Future<void>.delayed(const Duration(milliseconds: 1200), () {
        if (mounted && announcement == _announced) setState(() => _announced = 0);
      });
    }
    _hadBet = hasBet;
  }

  @override
  Widget build(BuildContext context) {
    final player = widget.player;
    final left = player.playerState == PlayerState.EXIT;
    final onTurn = isOnTurn(player);
    final ink = onTurn ? AppColors.ink : Colors.white;
    final deadline = player.turnDeadline, length = player.turnLength;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        InkBox(
          color: onTurn ? Colors.white : AppColors.deep,
          drop: 3,
          clip: true,
          child: Stack(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 3, 6, 5),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    LayoutBuilder(builder: (context, constraints) {
                      final avatar = PlayerAvatar(
                        player: player,
                        mascot: widget.mascot,
                        size: 36,
                        mood: moodOf(player, trickWinner: widget.trickWinner),
                        faded: left,
                      );
                      final marks = player.specialCount > 0 ? ChargedMarks(player) : null;
                      // With three opponents on the smallest phones the name needs all the room beside the portrait
                      final narrow = constraints.maxWidth < 90;
                      return Row(
                        spacing: narrow ? 4 : 7,
                        children: [
                          if (narrow && marks != null)
                            Stack(children: [avatar, Positioned(left: 0, top: 0, child: marks)])
                          else
                            avatar,
                          Expanded(
                            child: Text(
                              player.nickname,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.show(narrow ? 15 : 17, color: left ? AppColors.faint : ink),
                            ),
                          ),
                          if (!narrow && marks != null) marks,
                        ],
                      );
                    }),
                    SizedBox(
                      height: 25,
                      child: Row(
                        spacing: 4,
                        children: [
                          Expanded(
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(left ? 'uscito' : '${player.score} pt',
                                  style: AppText.body(14, color: left ? AppColors.loss : ink, height: 1.2)),
                            ),
                          ),
                          if (!left) FittedBox(fit: BoxFit.scaleDown, child: BetLamp(player)),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (onTurn && deadline != null && length != null)
                Positioned(left: 0, right: 0, bottom: 0, child: TurnClock(deadline: deadline, length: length)),
            ],
          ),
        ),
        if (_announced > 0)
          Positioned(
            left: -20,
            right: -20,
            bottom: -26,
            child: Center(
              child: PopIn(
                key: ValueKey(_announced),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: AppColors.ink, width: 3),
                  ),
                  child: Text('${player.bet}!', style: AppText.show(18, color: AppColors.ink)),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
