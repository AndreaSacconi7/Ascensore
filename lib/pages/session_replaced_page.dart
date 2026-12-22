import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/seed.dart';
import '../state/session_controller.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/mascot.dart';
import '../ui/theme.dart';

/// The account is now in use on another device; nothing reconnects until the player asks.
class SessionReplacedPage extends StatelessWidget {
  const SessionReplacedPage({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionController>();
    final mascot = context.select<Settings, Seed>((s) => s.mascot);
    return CenterOrScroll(
      maxWidth: 370,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 190, child: Mascot(mascot, mood: Mood.sad)),
          const SizedBox(height: 16),
          PaperBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Stai giocando altrove', style: AppText.show(28, color: AppColors.ink)),
                const SizedBox(height: 8),
                const Text(
                  'Il tuo profilo è aperto su un altro dispositivo, quindi qui ci siamo disconnessi. '
                  'Se giochi qui, l\'altro verrà disconnesso.',
                ),
                const SizedBox(height: 16),
                AppButton(label: 'Gioca qui', onPressed: session.playHere),
                const SizedBox(height: 12),
                if (session.canSignOut)
                  AppButton(label: 'Esci', color: ButtonColor.blue, onPressed: session.logOut)
                else
                  AppButton(label: 'Torna al menu', color: ButtonColor.blue, onPressed: session.leaveReplaced),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
