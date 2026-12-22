import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_controller.dart';
import '../state/match_controller.dart';
import '../state/session_controller.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/mascot.dart';
import '../ui/theme.dart';
import 'mascot_lift.dart';
import 'rules_sheet.dart';

/// The home: pick a mascot in the lift, choose who to play against, and go.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  late int _players = context.read<MatchController>().matchSize;
  late int _bots = context.read<MatchController>().offlineBots;
  // Against the bots by default: someone opening the link can play at once instead of waiting alone in a queue
  bool _offline = true;

  // The least the page needs to show the lift too; on shorter screens it scrolls
  static const _minHeight = 540.0;

  @override
  Widget build(BuildContext context) {
    // Creating the profile and connecting before the first online match
    final joining = context.select<AppController, bool>((app) => app.joining);
    return SafeArea(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final screen = constraints.biggest;
          // Phones held sideways and wide, short windows: the lift beside the choices
          final sideBySide = screen.width >= 700 && screen.height < 600;
          final height = math.max(screen.height, sideBySide ? 300.0 : _minHeight);
          return SingleChildScrollView(
            child: SizedBox(
              height: height,
              child: ContentWidth(
                maxWidth: sideBySide ? 860 : 440,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 18),
                  child: sideBySide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 24,
                          children: [
                            const Expanded(child: MascotLift()),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [const _TopRow(), _choices(joining: joining)],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            const _TopRow(),
                            SizedBox(height: (height * 0.03).clamp(14, 28)),
                            const Expanded(child: MascotLift()),
                            SizedBox(height: (height * 0.024).clamp(12, 22)),
                            _choices(joining: joining),
                          ],
                        ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _choices({required bool joining}) {
    final match = context.read<MatchController>();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SegmentedSwitch<bool>(
          values: const [true, false],
          selected: _offline,
          label: (offline) => offline ? 'Contro i bot' : 'Online',
          onChanged: (offline) => setState(() => _offline = offline),
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_offline ? 'Avversari' : 'Giocatori', style: AppText.body(14)),
                const SizedBox(height: 4),
                CountPicker(
                  values: _offline ? const [1, 2, 3] : const [2, 3, 4],
                  selected: _offline ? _bots : _players,
                  unit: _offline ? 'avversari' : 'giocatori',
                  onChanged: (count) => setState(() => _offline ? _bots = count : _players = count),
                ),
              ],
            ),
            Expanded(
              child: AppButton(
                label: 'GIOCA',
                big: true,
                loading: !_offline && joining,
                onPressed: () => _offline
                    ? match.playOffline(bots: _bots)
                    : context.read<AppController>().playOnline(players: _players),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

/// Who is playing, the sound, the rules, and the way out (only for email accounts: an anonymous profile is never signed
/// out of).
class _TopRow extends StatelessWidget {
  const _TopRow();

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionController>();
    final settings = context.watch<Settings>();
    final nickname = context.select<SessionController, String?>((s) => s.nickname);
    final canSignOut = context.select<SessionController, bool>((s) => s.canSignOut);
    return SizedBox(
      height: 52,
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: SizedBox.expand(
              child: InkBox(
                light: 3,
                lightColor: const Color(0x26FFFFFF),
                drop: 4,
                padding: const EdgeInsets.fromLTRB(3, 0, 10, 0),
                child: Row(
                  spacing: 9,
                  children: [
                    MascotAvatar(settings.mascot),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Flexible(
                            child: Text(
                              nickname ?? 'Tu',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: AppText.show(nickname == null ? 17 : 20),
                            ),
                          ),
                          // No profile yet: nothing to fill in until the first online match
                          if (nickname == null)
                            Flexible(
                              child: Text(
                                'Il nome lo scegli online',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: AppText.body(12, color: AppColors.soft, height: 1.2),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          SquareButton(
            icon: settings.sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
            tooltip: settings.sound ? 'Spegni i suoni' : 'Accendi i suoni',
            onPressed: () => settings.sound = !settings.sound,
          ),
          SquareButton(text: '?', tooltip: 'Come si gioca', onPressed: () => showRulesSheet(context)),
          if (canSignOut) SquareButton(icon: Icons.logout_rounded, tooltip: 'Esci', onPressed: session.logOut),
        ],
      ),
    );
  }
}
