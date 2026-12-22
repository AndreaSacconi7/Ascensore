import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/card_game.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/game_widgets.dart';
import '../ui/theme.dart';

const _rules = [
  (
    'Modalità',
    'Classica: solo carte napoletane. Speciale: stesse regole, più le carte speciali. Si cambia accanto a GIOCA.',
  ),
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
  (
    'Carte speciali',
    'Solo nella modalità Speciale. Ne porti due e ne usi al massimo una per mano, quando brillano. Poi si ricaricano: '
        'ogni mano vale 1 piano, 2 se centri la scommessa. All\'ultimo piano tornano tutte cariche.',
  ),
  (
    'Montacarichi',
    'Chi vince online riceve un carico. Scegli quale far salire, uno alla volta: fa un piano all\'ora e in cima si '
        'apre. Dentro ci sono carte speciali.',
  ),
  (
    'Premi',
    'Trofei, denari e carichi si vincono solo online. I trofei ti fanno salire in classifica e nel palazzo, con un '
        'premio a ogni piano; chi abbandona una partita ne perde. Offline ti alleni contro i bot.',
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
        const PaperTitle('Come si gioca'),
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
