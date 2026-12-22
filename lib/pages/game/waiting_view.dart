import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/seed.dart';
import '../../state/match_controller.dart';
import '../../state/session_controller.dart';
import '../../state/settings.dart';
import '../../ui/components.dart';
import '../../ui/mascot.dart';
import '../../ui/sounds.dart';
import '../../ui/suits.dart';
import '../../ui/theme.dart';

/// Matchmaking: the players already in the lift, and the places still free.
class WaitingView extends StatelessWidget {
  const WaitingView({super.key});

  @override
  Widget build(BuildContext context) {
    final match = context.watch<MatchController>();
    final myNickname = context.select<SessionController, String?>((s) => s.nickname);
    final mine = context.select<Settings, Seed>((s) => s.mascot);
    final room = match.waitingRoom;
    final size = room?.playersPerMatch ?? match.matchSize;
    final joined = (room?.players ?? const <String>[]).take(size).toList();
    final missing = size - joined.length;
    final mascots = mascotsAt(joined, me: myNickname, mine: mine);
    final seatHeight = math.min(190.0, math.max(120.0, MediaQuery.sizeOf(context).height * 0.26));

    Widget seat(int i) => SizedBox(
          height: seatHeight,
          child: i < joined.length
              ? _Passenger(
                  key: ValueKey(joined[i]),
                  name: joined[i] == myNickname ? 'Tu' : joined[i],
                  mascot: mascots[joined[i]]!,
                )
              : InkBox(
                  border: 4,
                  radius: 18,
                  drop: 5,
                  child: Center(child: Text('in attesa', style: AppText.show(20, color: AppColors.faint))),
                ),
        );

    return CenterOrScroll(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            child: OutlinedText(missing == 0 ? 'Si parte!' : 'Tieni la porta!', size: 38, stroke: 7),
          ),
          Semantics(
            liveRegion: true,
            child: Text(
              switch (missing) {
                0 => 'Tutti a bordo',
                1 => 'Manca 1 giocatore',
                _ => 'Mancano $missing giocatori',
              },
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 10),
          // The only one there is online for now
          const Center(child: InkTag('Modalità Classica', size: 16)),
          const SizedBox(height: 20),
          for (var row = 0; row < size; row += 2) ...[
            Row(
              spacing: 12,
              children: [
                Expanded(child: seat(row)),
                Expanded(child: row + 1 < size ? seat(row + 1) : const SizedBox()),
              ],
            ),
            const SizedBox(height: 14),
          ],
          const SizedBox(height: 8),
          AppButton(label: 'Annulla', color: ButtonColor.red, onPressed: match.leaveGame),
        ],
      ),
    );
  }
}

/// Someone who made it into the lift.
class _Passenger extends StatefulWidget {
  final String name;
  final Seed mascot;

  const _Passenger({super.key, required this.name, required this.mascot});

  @override
  State<_Passenger> createState() => _PassengerState();
}

class _PassengerState extends State<_Passenger> {
  @override
  void initState() {
    super.initState();
    context.read<Sounds>().play(Sound.card);
  }

  @override
  Widget build(BuildContext context) {
    return PopIn(
      duration: const Duration(milliseconds: 350),
      child: InkBox(
        color: widget.mascot.wall,
        border: 4,
        radius: 18,
        drop: 5,
        padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
        child: Column(
          children: [
            Expanded(child: Mascot(widget.mascot, mood: Mood.happy)),
            FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(widget.name, size: 20)),
          ],
        ),
      ),
    );
  }
}
