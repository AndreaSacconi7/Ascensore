import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:provider/provider.dart';

import '../model/player.dart';
import '../model/player_state.dart';
import '../model/seed.dart';
import '../state/match_controller.dart';
import '../state/session_controller.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/mascot.dart';
import '../ui/sounds.dart';
import '../ui/suits.dart';
import '../ui/theme.dart';

/// The final standing as a building: the winner in the penthouse, the last one in the cellar.
class GameOverScreen extends StatefulWidget {
  const GameOverScreen({super.key});

  @override
  State<GameOverScreen> createState() => _GameOverScreenState();
}

class _GameOverScreenState extends State<GameOverScreen> {
  @override
  void initState() {
    super.initState();
    context.read<Sounds>().play(Sound.bell);
  }

  @override
  Widget build(BuildContext context) {
    final match = context.watch<MatchController>();
    // A guest with email accounts on goes back to the login page, everyone else to the menu
    final toLogin = context.select<SessionController, bool>((s) => s.emailAccounts && s.isGuest);
    final mine = context.select<Settings, Seed>((s) => s.mascot);
    final game = match.game;
    final me = match.me;
    if (game == null || me == null) return const SizedBox.shrink();

    final ranking = List.of(game.players)..sort((a, b) => b.score.compareTo(a.score));
    final mascots = mascotsAt(game.players.map((p) => p.nickname), me: me.nickname, mine: mine);
    final myPosition = ranking.indexOf(me) + 1;
    final won = myPosition == 1;
    final screenHeight = MediaQuery.sizeOf(context).height;
    final floorHeight = math.max(74.0, math.min(112.0, screenHeight * (screenHeight < 700 ? 0.135 : 0.15)));

    return Stack(
      children: [
        if (won) const Positioned.fill(child: _Confetti()),
        CenterOrScroll(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              FittedBox(
                fit: BoxFit.scaleDown,
                child: OutlinedText(won ? 'Hai vinto!' : 'Partita finita', size: 38, stroke: 8),
              ),
              Text(
                won ? 'Sei arrivato in cima all\'ascensore.' : 'Ti sei classificato $myPosition° su ${ranking.length}.',
                textAlign: TextAlign.center,
              ),
              SizedBox(height: math.min(64, screenHeight * (screenHeight < 700 ? 0.02 : 0.07))),
              const SizedBox(height: 26, child: CustomPaint(painter: _RoofPainter())),
              for (var i = 0; i < ranking.length; i++)
                _Floor(
                  height: floorHeight,
                  name: i == 0 ? 'Attico' : (i == ranking.length - 1 ? 'Cantina' : '${i + 1}° posto'),
                  player: ranking[i],
                  mascot: mascots[ranking[i].nickname]!,
                  mood: i == 0 ? Mood.happy : (i == ranking.length - 1 ? Mood.sad : Mood.ok),
                  isMe: ranking[i] == me,
                ),
              Container(
                height: 12,
                decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(6)),
              ),
              const SizedBox(height: 22),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    child: AppButton(
                      label: toLogin ? 'Esci' : 'Menu',
                      color: ButtonColor.blue,
                      onPressed: match.backToMenu,
                    ),
                  ),
                  // Same kind of match: online with the same size, or offline with the same bots
                  Expanded(child: AppButton(label: 'Gioca ancora', onPressed: match.playAgain)),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One floor of the building: who lives there, looking out of the window.
class _Floor extends StatelessWidget {
  final double height;
  final String name;
  final Player player;
  final Seed mascot;
  final Mood mood;
  final bool isMe;

  const _Floor({
    required this.height,
    required this.name,
    required this.player,
    required this.mascot,
    required this.mood,
    required this.isMe,
  });

  @override
  Widget build(BuildContext context) {
    final left = player.playerState == PlayerState.EXIT;
    const wall = BorderSide(color: AppColors.ink, width: 4);
    return Container(
      height: height,
      margin: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: isMe ? AppColors.gold : const Color(0xFFFFE9BD),
        border: const Border(left: wall, right: wall, bottom: wall),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: 90,
            decoration: BoxDecoration(color: mascot.wall, border: const Border(right: wall)),
            child: Opacity(opacity: left ? 0.45 : 1, child: Mascot(mascot, mood: mood)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  player.nickname,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppText.show(21, color: AppColors.ink),
                ),
                Text(name, style: AppText.body(14, color: AppColors.ink, height: 1.3)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Center(
            child: Text(left ? 'uscito' : '${player.score}', style: AppText.show(left ? 18 : 24, color: AppColors.ink)),
          ),
          const SizedBox(width: 12),
        ],
      ),
    );
  }
}

class _RoofPainter extends CustomPainter {
  const _RoofPainter();

  @override
  void paint(Canvas canvas, Size size) {
    Path slope(double inset) => Path()
      ..addPolygon([
        Offset(size.width * 0.05 + inset, inset),
        Offset(size.width * 0.95 - inset, inset),
        Offset(size.width - inset * 1.6, size.height - inset),
        Offset(inset * 1.6, size.height - inset),
      ], true);
    canvas
      ..drawPath(slope(0), Paint()..color = AppColors.ink)
      ..drawPath(slope(4), Paint()..color = AppColors.red);
  }

  @override
  bool shouldRepaint(_RoofPainter old) => false;
}

/// The four suits raining down on the winner.
class _Confetti extends StatefulWidget {
  const _Confetti();

  @override
  State<_Confetti> createState() => _ConfettiState();
}

class _ConfettiState extends State<_Confetti> with SingleTickerProviderStateMixin {
  final _seconds = ValueNotifier<double>(0);
  late final Ticker _ticker = createTicker((elapsed) => _seconds.value = elapsed.inMicroseconds / 1e6);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final still = MediaQuery.disableAnimationsOf(context);
    if (still && _ticker.isActive) _ticker.stop();
    if (!still && !_ticker.isActive) _ticker.start();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _seconds.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MediaQuery.disableAnimationsOf(context)
      ? const SizedBox.shrink()
      : RepaintBoundary(child: CustomPaint(painter: _ConfettiPainter(_seconds)));
}

class _ConfettiPainter extends CustomPainter {
  final ValueNotifier<double> seconds;

  _ConfettiPainter(this.seconds) : super(repaint: seconds);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.clipRect(Offset.zero & size);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.ink;
    for (var i = 0; i < 16; i++) {
      final seed = mascotOrder[i % mascotOrder.length];
      final fall = ((seconds.value + i * 0.6) / (3 + i % 5 * 0.7)) % 1;
      canvas
        ..save()
        ..translate(size.width * ((i * 37) % 96) / 100 + 12, -30 + fall * (size.height + 60))
        ..rotate(fall * 3 * math.pi)
        ..translate(-12, -12);
      paintSuitIcon(canvas, seed, fill: Paint()..color = seed.color, stroke: outline);
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_ConfettiPainter old) => old.seconds != seconds;
}
