import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../message/leaderboard.dart';
import '../../state/session_controller.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/theme.dart';

/// The players with the most trophies, and where this one is.
Future<void> showLeaderboardSheet(BuildContext context, Leaderboard leaderboard) {
  final me = context.read<SessionController>().nickname;
  final listed = leaderboard.players.any((player) => player.nickname == me);
  return showPaper<void>(
    context,
    label: 'Classifica',
    builder: (context) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const PaperTitle('Classifica'),
        if (leaderboard.players.isEmpty) const Text('Nessuno ha ancora vinto trofei: il primo posto è libero.'),
        for (final (:place, :nickname, :trophies) in leaderboard.players)
          _Row(place: place, nickname: nickname, trophies: trophies, isMe: nickname == me),
        if (!listed) ...[
          const SizedBox(height: 10),
          if (leaderboard.trophies > 0)
            _Row(place: leaderboard.place, nickname: me ?? 'Tu', trophies: leaderboard.trophies, isMe: true)
          else
            const PaperNote('Vinci trofei online per entrare in classifica.'),
        ],
        const SizedBox(height: 4),
      ],
    ),
  );
}

class _Row extends StatelessWidget {
  final int place;
  final String nickname;
  final int trophies;
  final bool isMe;

  const _Row({required this.place, required this.nickname, required this.trophies, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final style = AppText.show(18, color: AppColors.ink);
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(color: isMe ? AppColors.gold : null, borderRadius: BorderRadius.circular(9)),
        child: Row(
          spacing: 8,
          children: [
            SizedBox(
              width: 46,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text('$place°', style: style),
              ),
            ),
            Expanded(child: Text(nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: style)),
            Drawing.icon(GameIcon.trophy, size: 20),
            Text('$trophies', style: style, semanticsLabel: '$trophies trofei'),
          ],
        ),
      ),
    );
  }
}
