import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/game.dart';
import '../../model/game_rules.dart';
import '../../model/player_state.dart';
import '../../state/match_controller.dart';
import '../../ui/components.dart';
import '../../ui/floor_dial.dart';
import '../../ui/game_widgets.dart';
import '../../ui/suits.dart';
import '../../ui/theme.dart';
import '../rules_sheet.dart';

/// The way out and the rules, the floor dial, and the briscola.
class GameTopBar extends StatelessWidget {
  final Game game;

  /// The set on the table: the one before the game's while its results are shown.
  final int setNumber;
  final bool short;

  const GameTopBar({super.key, required this.game, required this.setNumber, required this.short});

  @override
  Widget build(BuildContext context) {
    final button = short ? 38.0 : 46.0;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 8,
      children: [
        SizedBox(
          width: button * 2 + 6,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                spacing: 6,
                children: [
                  SquareButton(
                    icon: Icons.close_rounded,
                    color: ButtonColor.red,
                    size: button,
                    tooltip: 'Abbandona la partita',
                    onPressed: () => _confirmLeave(context),
                  ),
                  SquareButton(
                    text: '?',
                    size: button,
                    tooltip: 'Come si gioca',
                    onPressed: () => showRulesSheet(context),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text('Mano $setNumber/${game.totalSets}', style: AppText.body(14, height: 1.15)),
              ),
            ],
          ),
        ),
        Expanded(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: short ? 132 : 178),
              child: FloorDial(
                floor: GameRules.handSize(setNumber - 1, game.maxHandSize),
                topFloor: game.maxHandSize,
                goingUp: setNumber < game.maxHandSize,
                setNumber: setNumber,
                totalSets: game.totalSets,
              ),
            ),
          ),
        ),
        SizedBox(width: button * 2 + 6, child: Align(alignment: Alignment.topRight, child: _briscola())),
      ],
    );
  }

  Widget _briscola() {
    final briscola = game.briscola;
    final width = short ? 34.0 : 42.0;
    return Tooltip(
      message: briscola == null && game.isPeakSet
          ? 'Mano da ${game.maxHandSize}: la briscola è il seme della prima carta di ogni presa'
          : 'Briscola',
      child: Padding(
        // Room for the gold frame around the card
        padding: const EdgeInsets.only(top: 6, right: 6),
        child: Column(
          children: [
            if (briscola != null)
              PlayingCard(card: briscola, width: width, highlighted: true)
            else
              CardFrame(
                width: width,
                color: AppColors.deep,
                highlighted: true,
                child: Center(child: Text('?', style: AppText.show(24))),
              ),
            const SizedBox(height: 9),
            Text(
              briscola?.seed.label ?? (game.isPeakSet ? '1ª carta' : ''),
              style: AppText.body(short ? 13 : 14, height: 1.2),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmLeave(BuildContext context) async {
    final match = context.read<MatchController>();
    final others = game.players.where((p) => p.playerState != PlayerState.EXIT).length - 1;
    final leave = await showPaper<bool>(
      context,
      label: 'Abbandonare la partita?',
      builder: (context) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('Scendi qui?', style: AppText.show(28, color: AppColors.ink)),
          const SizedBox(height: 8),
          Text(match.isOffline
              ? 'La partita offline finisce qui.'
              : others <= 1
                  ? 'Non potrai rientrare, vincerà l\'altro giocatore e perdi fino a 10 trofei.'
                  : 'Non potrai rientrare. Gli altri continueranno senza di te e perdi fino a 10 trofei.'),
          const SizedBox(height: 16),
          Row(
            spacing: 12,
            children: [
              Expanded(
                child: AppButton(
                  label: 'Abbandona',
                  color: ButtonColor.red,
                  onPressed: () => Navigator.of(context).pop(true),
                ),
              ),
              Expanded(
                child: AppButton(
                  label: 'Resta',
                  color: ButtonColor.green,
                  onPressed: () => Navigator.of(context).pop(false),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
        ],
      ),
    );
    if (leave == true) match.leaveGame();
  }
}
