import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/card_game.dart';
import '../../model/game.dart';
import '../../model/player.dart';
import '../../model/player_state.dart';
import '../../ui/components.dart';
import '../../ui/game_widgets.dart';
import '../../ui/sounds.dart';
import '../../ui/theme.dart';

/// The lift cabin: brass walls around the green felt with the current trick, your card at the bottom and the
/// opponents' around it. Cards slam onto it, and fly to whoever takes them. Drop a card on it to play it.
class TableView extends StatefulWidget {
  final Game game;
  final Player me;
  final List<Player> opponents;

  /// Tricks in the set on the table.
  final int tricks;

  /// The set is over: its last trick is still shown.
  final bool setOver;
  final bool Function(CardGame card) canDrop;
  final void Function(CardGame card) onDrop;

  /// Shown over the middle of the table, e.g. your bet while the table is still empty.
  final Widget? overlay;

  const TableView({
    super.key,
    required this.game,
    required this.me,
    required this.opponents,
    required this.tricks,
    required this.setOver,
    required this.canDrop,
    required this.onDrop,
    this.overlay,
  });

  @override
  State<TableView> createState() => _TableViewState();
}

class _TableViewState extends State<TableView> with SingleTickerProviderStateMixin {
  late final AnimationController _collect;

  // The match changes in place, so what was on the table at the last update is remembered here
  Map<Player, CardGame> _cards = const {};
  Player? _winner;

  // A trick on its way to its winner
  Map<Player, CardGame> _collected = const {};
  Player? _collector;

  // Where cards sit, as fractions of the table: yours, then the opponents by how many they are, clockwise
  static const _mySpot = Offset(0.5, 0.77);
  static const _spots = {
    1: [Offset(0.5, 0.25)],
    2: [Offset(0.24, 0.31), Offset(0.76, 0.31)],
    3: [Offset(0.19, 0.42), Offset(0.5, 0.25), Offset(0.81, 0.42)],
  };

  Map<Player, CardGame> _onTable() => {
        for (final player in widget.game.players)
          if (player.playedCard case final card?) player: card,
      };

  Player? _trickWinner() {
    final name = widget.game.trickWinner;
    return name == null ? null : widget.game.playerNamed(name);
  }

  @override
  void initState() {
    super.initState();
    _collect = AnimationController(vsync: this, duration: const Duration(milliseconds: 350))
      ..addStatusListener((status) {
        if (status.isCompleted) setState(() => _collected = const {});
      });
    _cards = _onTable();
    _winner = _trickWinner();
  }

  @override
  void didUpdateWidget(TableView oldWidget) {
    super.didUpdateWidget(oldWidget);
    final cards = _onTable(), winner = _trickWinner();
    final sounds = context.read<Sounds>();
    if (cards.length > _cards.length) sounds.play(Sound.card);
    if (winner == widget.me && _winner != winner) sounds.play(Sound.trick);
    if (cards.isEmpty && _cards.isNotEmpty && _winner != null) {
      _collected = _cards;
      _collector = _winner;
      _collect.forward(from: 0);
    }
    _cards = cards;
    _winner = winner;
  }

  @override
  void dispose() {
    _collect.dispose();
    super.dispose();
  }

  Offset _spotOf(Player player) {
    if (player == widget.me) return _mySpot;
    final spots = _spots[widget.opponents.length] ?? _spots[3]!;
    return spots[math.max(0, widget.opponents.indexOf(player)) % spots.length];
  }

  @override
  Widget build(BuildContext context) {
    return DragTarget<CardGame>(
      onWillAcceptWithDetails: (details) => widget.canDrop(details.data),
      onAcceptWithDetails: (details) => widget.onDrop(details.data),
      builder: (context, candidates, rejected) => InkBox(
        color: AppColors.amber,
        border: 4,
        radius: 24,
        ring: 3,
        drop: 5,
        padding: const EdgeInsets.all(7),
        child: InkBox(
          gradient: AppColors.felt,
          border: 4,
          radius: 14,
          child: LayoutBuilder(builder: (context, constraints) => _felt(constraints.biggest, candidates.isNotEmpty)),
        ),
      ),
    );
  }

  Widget _felt(Size size, bool hovering) {
    final game = widget.game;
    final playing = widget.overlay == null &&
        (_cards.isNotEmpty || game.players.any((p) => p.playerState == PlayerState.PUT) || game.trickWinner != null);
    // Two cards, one above the other, always fit
    final cardWidth = math.min(76.0, math.min(size.height * 0.29, size.width * 0.21));
    final cardHeight = cardWidth / PlayingCard.aspectRatio;

    Widget at(Offset spot, Widget child, {Key? key}) => Positioned(
          key: key,
          left: spot.dx * size.width - cardWidth / 2,
          top: spot.dy * size.height - cardHeight / 2,
          width: cardWidth,
          height: cardHeight,
          child: child,
        );

    final seats = [
      for (final p in game.players)
        if (p.playerState != PlayerState.EXIT) p
    ]
      // The winning card, with its burst, goes over the others
      ..sort((a, b) => (a == _winner ? 1 : 0) - (b == _winner ? 1 : 0));

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (playing) ...[
          Positioned(left: 8, top: 8, child: _trickCounter()),
          for (final player in seats)
            at(
              _spotOf(player),
              key: ValueKey(player.nickname),
              switch (_cards[player]) {
                final card? => _SlammedCard(
                    key: ValueKey(card),
                    card: card,
                    width: cardWidth,
                    from: Offset((_spotOf(player).dx - 0.5) * 300, player == widget.me ? 180 : -140),
                    winner: player == _winner,
                  ),
                null => _CardSpot(due: player.playerState == PlayerState.PUT || (hovering && player == widget.me)),
              },
            ),
        ],
        if (_collected.isNotEmpty && _collector != null)
          for (final MapEntry(key: player, value: card) in _collected.entries)
            at(
              _spotOf(player),
              AnimatedBuilder(
                animation: _collect,
                builder: (context, child) {
                  final t = Curves.easeIn.transform(_collect.value);
                  final way = _spotOf(_collector!) - _spotOf(player);
                  return Transform.translate(
                    offset:
                        Offset(way.dx * size.width, way.dy * size.height + (_collector == widget.me ? 150 : -150)) * t,
                    child: Transform.scale(scale: 1 - 0.65 * t, child: Opacity(opacity: 1 - t, child: child)),
                  );
                },
                child: PlayingCard(card: card, width: cardWidth),
              ),
            ),
        if (widget.overlay != null)
          Positioned.fill(
            // Bigger than a small table: it shrinks rather than losing its button
            child: Center(child: FittedBox(fit: BoxFit.scaleDown, child: widget.overlay)),
          ),
      ],
    );
  }

  Widget _trickCounter() {
    final game = widget.game;
    final trick = widget.setOver ? widget.tricks : (game.trickWinner != null ? game.round : game.round + 1);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(color: const Color(0xFF0A5C38), borderRadius: BorderRadius.circular(10)),
      child: Text('Presa ${trick.clamp(1, widget.tricks)}/${widget.tricks}', style: AppText.show(16)),
    );
  }
}

/// A card landing on the felt a little askew. The one that takes the trick grows over a burst.
class _SlammedCard extends StatelessWidget {
  final CardGame card;
  final double width;
  final Offset from;
  final bool winner;

  const _SlammedCard({super.key, required this.card, required this.width, required this.from, required this.winner});

  @override
  Widget build(BuildContext context) {
    // The same card always lies at the same angle, up to 6 degrees either way
    final tilt = ((card.seed.index * 10 + card.value) * 37 % 13 - 6) * math.pi / 180;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: const Duration(milliseconds: 280),
      curve: const Cubic(0.3, 1.5, 0.6, 1),
      builder: (context, t, child) => Transform.translate(
        offset: from * (1 - t),
        child: Transform.scale(scale: 1.5 - 0.5 * t, child: child),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        alignment: Alignment.center,
        children: [
          if (winner)
            Positioned(
              left: -width * 0.55,
              right: -width * 0.55,
              top: -width * 0.45,
              bottom: -width * 0.45,
              child: const PopIn(child: CustomPaint(painter: _BurstPainter(), size: Size.infinite)),
            ),
          AnimatedScale(
            duration: const Duration(milliseconds: 200),
            scale: winner ? 1.14 : 1,
            child: Transform.rotate(angle: tilt, child: PlayingCard(card: card, width: width)),
          ),
        ],
      ),
    );
  }
}

/// Where a card will land: a dashed outline, or a blinking gold one for whoever has to play.
class _CardSpot extends StatefulWidget {
  final bool due;

  const _CardSpot({required this.due});

  @override
  State<_CardSpot> createState() => _CardSpotState();
}

class _CardSpotState extends State<_CardSpot> with SingleTickerProviderStateMixin {
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.due) _blink.repeat(reverse: true);
  }

  @override
  void didUpdateWidget(_CardSpot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.due == oldWidget.due) return;
    widget.due ? _blink.repeat(reverse: true) : _blink.reset();
  }

  @override
  void dispose() {
    _blink.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => CustomPaint(painter: _SpotPainter(due: widget.due, blink: _blink));
}

class _SpotPainter extends CustomPainter {
  final bool due;
  final Animation<double> blink;

  _SpotPainter({required this.due, required this.blink}) : super(repaint: blink);

  @override
  void paint(Canvas canvas, Size size) {
    final outline = RRect.fromRectAndRadius((Offset.zero & size).deflate(1.5), const Radius.circular(10));
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..color = due ? AppColors.gold.withValues(alpha: 1 - 0.65 * blink.value) : const Color(0x50FFFFFF);
    if (due) {
      canvas.drawRRect(outline, paint);
      return;
    }
    for (final metric in (Path()..addRRect(outline)).computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 12) {
        canvas.drawPath(metric.extractPath(at, at + 7), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_SpotPainter old) => old.due != due;
}

class _BurstPainter extends CustomPainter {
  const _BurstPainter();

  // Percentages of the box
  static const _points = [
    (50, 0), (58, 25), (75, 7), (74, 32), (97, 25), (80, 45), (100, 58), (76, 62), (86, 86), (62, 75), //
    (54, 100), (42, 77), (20, 92), (25, 66), (0, 66), (20, 48), (3, 28), (28, 32), (27, 8), (43, 25),
  ];

  @override
  void paint(Canvas canvas, Size size) {
    final star = Path()
      ..addPolygon([for (final (x, y) in _points) Offset(x * size.width / 100, y * size.height / 100)], true);
    canvas.drawPath(star, Paint()..color = AppColors.gold);
  }

  @override
  bool shouldRepaint(_BurstPainter old) => false;
}
