import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/match_controller.dart';
import '../ui/components.dart';
import '../ui/theme.dart';

/// Pick how many computer opponents to play against, then start right away (no account needed).
Future<void> showOfflineSheet(BuildContext context) =>
    showPaper<void>(context, label: 'Gioca contro i bot', builder: (context) => const _OfflineSheet());

class _OfflineSheet extends StatefulWidget {
  const _OfflineSheet();

  @override
  State<_OfflineSheet> createState() => _OfflineSheetState();
}

class _OfflineSheetState extends State<_OfflineSheet> {
  late int _bots = context.read<MatchController>().offlineBots;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('Contro i bot', style: AppText.show(28, color: AppColors.ink)),
        const SizedBox(height: 8),
        const Text('Senza account e senza connessione. Quanti avversari?'),
        const SizedBox(height: 14),
        Center(
          child: CountPicker(
            values: const [1, 2, 3],
            selected: _bots,
            unit: 'avversari',
            onChanged: (bots) => setState(() => _bots = bots),
          ),
        ),
        const SizedBox(height: 18),
        AppButton(
          label: 'Gioca',
          onPressed: () {
            Navigator.of(context).pop();
            context.read<MatchController>().playOffline(bots: _bots);
          },
        ),
        const SizedBox(height: 4),
      ],
    );
  }
}
