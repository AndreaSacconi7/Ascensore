import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/card_game.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/game_widgets.dart';
import '../ui/theme.dart';

const _rules = [
  (
    'L\'ascensore',
    'Parti con 1 carta, poi 2, fino a 10; poi si ridiscende fino a 1. In tutto sono 19 mani.',
  ),
  (
    'La scommessa',
    'A ogni mano dici quante prese farai. L\'ultimo non può far tornare il totale uguale alle carte in mano: qualcuno '
        'deve sbagliare.',
  ),
  (
    'Le prese',
    'Rispondi al seme della prima carta, se ce l\'hai. Vince la briscola più alta; senza briscole, la carta più alta '
        'del seme di uscita.',
  ),
  (_strength, 'Asso, Tre, Re, Cavallo, Fante, poi dal 7 al 2.'),
  ('L\'ultimo piano', 'Con 10 carte la briscola è il seme della prima carta di ogni presa.'),
  (
    'Punti',
    'Centrata: 10 punti, più 10 per ogni presa. Mancata: meno 10 per ogni presa di differenza.',
  ),
];
const _strength = 'Forza delle carte';

/// How to play.
Future<void> showRulesSheet(BuildContext context) {
  final seed = context.read<Settings>().mascot;
  return showPaper<void>(
    context,
    label: 'Come si gioca',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(child: Text('Come si gioca', style: AppText.show(28, color: AppColors.ink))),
            SquareButton(
              icon: Icons.close_rounded,
              color: ButtonColor.red,
              tooltip: 'Chiudi',
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
        const SizedBox(height: 12),
        for (final (title, text) in _rules) ...[
          const Divider(height: 3, thickness: 3, color: AppColors.paperLine),
          const SizedBox(height: 12),
          Text(title, style: AppText.show(20, color: AppColors.ink)),
          const SizedBox(height: 4),
          Text(text),
          if (title == _strength) ...[
            const SizedBox(height: 8),
            LayoutBuilder(
              builder: (context, constraints) => Row(
                spacing: 5,
                children: [
                  for (final value in const [1, 3, 10, 9, 8, 7])
                    PlayingCard(card: CardGame(seed, value), width: (constraints.maxWidth - 25) / 6, border: 2),
                ],
              ),
            ),
          ],
          const SizedBox(height: 12),
        ],
      ],
    ),
  );
}
