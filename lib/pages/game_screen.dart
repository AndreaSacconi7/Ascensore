import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../model/card_game.dart';
import '../model/game.dart';
import '../model/game_rules.dart';
import '../model/my_self_player.dart';
import '../model/player_state.dart';
import '../model/seed.dart';
import '../model/set_result_animation_state.dart';
import '../state/match_controller.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/game_widgets.dart';
import '../ui/mascot.dart';
import '../ui/suits.dart';
import '../ui/theme.dart';
import 'game/bet_panel.dart';
import 'game/game_top_bar.dart';
import 'game/hand_fan.dart';
import 'game/lift_doors.dart';
import 'game/opponent_tile.dart';
import 'game/seating.dart';
import 'game/status_pill.dart';
import 'game/table_view.dart';
import 'game/waiting_view.dart';

class GameScreen extends StatelessWidget {
  const GameScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final match = context.watch<MatchController>();
    final mine = context.select<Settings, Seed>((s) => s.mascot);
    if (match.phase == MatchPhase.waiting) return const WaitingView();
    final game = match.game;
    final me = match.me;
    // The match is about to arrive: it starts, or comes back after a reconnection, behind closed doors
    if (game == null || me == null) return const ClosedDoors();

    final mascots = mascotsAt(game.players.map((p) => p.nickname), me: me.nickname, mine: mine);
    return Stack(
      children: [
        Positioned.fill(child: SafeArea(child: _Table(match: match, game: game, me: me, mascots: mascots))),
        Positioned.fill(child: LiftDoors(match: match, game: game, me: me, mascots: mascots)),
      ],
    );
  }
}

class _Table extends StatefulWidget {
  final MatchController match;
  final Game game;
  final MySelfPlayer me;
  final Map<String, Seed> mascots;

  const _Table({required this.match, required this.game, required this.me, required this.mascots});

  @override
  State<_Table> createState() => _TableState();
}

class _TableState extends State<_Table> {
  CardGame? _lifted;

  Game get game => widget.game;
  MySelfPlayer get me => widget.me;

  bool get _canPlay => me.playerState == PlayerState.PUT;

  // Below this height everything is scaled down: very short windows
  static const _minHeight = 540.0;

  // Below this one the dial and the cards are smaller, and the status line leaves its place to the bet panel
  static const _shortHeight = 700.0;

  // Phones held sideways: players on the left, table and hand on the right. Scaled down below this height
  static const _minWideHeight = 440.0;

  @override
  void didUpdateWidget(_Table oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_canPlay || !me.handCards.contains(_lifted)) _lifted = null;
  }

  // The card that leads the trick, unless it is up to you
  CardGame? get _leadCard {
    final leader = game.playerOrder.isEmpty ? null : game.playerOrder.first;
    return leader == me ? null : leader?.playedCard;
  }

  // Mirrors the server rule so the hand can dim cards you may not play
  bool _isPlayable(CardGame card) => GameRules.isValidCard(leadCard: _leadCard, hand: me.handCards, card: card);

  void _explainBlocked() {
    final lead = _leadCard;
    widget.match.showNotice(lead == null ? 'Non puoi giocare questa carta' : 'Devi rispondere a ${lead.seed.label}');
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final wide =
            constraints.maxHeight < _shortHeight && constraints.maxWidth > math.max(700, constraints.maxHeight * 1.5);
        final height = math.max(constraints.maxHeight, wide ? _minWideHeight : _minHeight);
        final width = math.min(wide ? 1000.0 : 560.0, constraints.maxWidth * height / constraints.maxHeight);
        return Center(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(width: width, height: height, child: wide ? _wideLayout(height) : _tallLayout(height)),
          ),
        );
      },
    );
  }

  // While its results are shown, the hand on the table is the one before the match's
  bool get _setOver => widget.match.lastSetResult != SetResultAnimationState.none;
  int get _setNumber => _setOver ? game.setNumber - 1 : game.setNumber;

  bool get _betting => me.playerState == PlayerState.BET;

  Widget _tallLayout(double height) {
    final short = height < _shortHeight;
    final parts = [
      const SizedBox(height: 8),
      GameTopBar(game: game, setNumber: _setNumber, short: short),
      const SizedBox(height: 8),
      _opponents(),
      const SizedBox(height: 11),
      Expanded(child: _cabin(betButton: math.min(52, height * 0.064))),
      const SizedBox(height: 12),
      if (!(short && _betting)) ...[_status(), const SizedBox(height: 8)],
      // The lifted card goes over your tile
      Column(children: [_myTile(), _hand(math.min(88, height * (short ? 0.104 : 0.11)))]),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10),
      // Laid out from top to bottom as listed, but painted from the last to the first: the bets popping out of the
      // opponents' tiles go over the table
      child: Column(verticalDirection: VerticalDirection.up, children: parts.reversed.toList()),
    );
  }

  Widget _wideLayout(double height) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(10, 8, 10, 0),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          SizedBox(
            width: 330,
            child: Column(
              children: [
                GameTopBar(game: game, setNumber: _setNumber, short: true),
                const SizedBox(height: 10),
                _opponents(),
                const Spacer(),
                _myTile(),
                const SizedBox(height: 16),
              ],
            ),
          ),
          Expanded(
            child: Column(
              children: [
                Expanded(child: _cabin(betButton: 40)),
                const SizedBox(height: 12),
                _status(),
                _hand(math.min(88, height * 0.15)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _opponents() {
    final opponents = opponentsFrom(game, me);
    return Center(
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: opponents.length == 1 ? 190 : double.infinity),
        child: Row(
          spacing: 8,
          children: [
            for (final player in opponents)
              Expanded(
                child: OpponentTile(
                  key: ValueKey(player.nickname),
                  player: player,
                  mascot: widget.mascots[player.nickname] ?? Seed.COINS,
                  trickWinner: game.trickWinner,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _cabin({required double betButton}) {
    return TableView(
      game: game,
      me: me,
      opponents: opponentsFrom(game, me),
      tricks: GameRules.handSize(_setNumber - 1, game.maxHandSize),
      setOver: _setOver,
      canDrop: (card) => _canPlay && _isPlayable(card),
      onDrop: widget.match.putCard,
      // Betting happens on the empty table, so your hand stays visible below
      overlay: _betting
          ? BetPanel(
              key: ValueKey('bet-${game.setNumber}'),
              game: game,
              me: me,
              onBet: widget.match.setBet,
              buttonSize: betButton,
            )
          : null,
    );
  }

  Widget _status() => StatusPill(game: game, me: me, cardLifted: _lifted != null);

  Widget _hand(double cardWidth) {
    return HandFan(
      cards: me.handCards,
      cardWidth: cardWidth,
      canPlay: _canPlay,
      lifted: _lifted,
      isPlayable: _isPlayable,
      onLift: (card) => setState(() => _lifted = card),
      onPlay: widget.match.putCard,
      onBlocked: (_) => _explainBlocked(),
    );
  }

  Widget _myTile() {
    final deadline = me.turnDeadline, length = me.turnLength;
    return InkBox(
      drop: 3,
      clip: true,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(2, 3, 8, 5),
            child: Row(
              spacing: 8,
              children: [
                MascotAvatar(
                  widget.mascots[me.nickname] ?? Seed.COINS,
                  mood: moodOf(me, trickWinner: game.trickWinner),
                ),
                Expanded(
                  child: Text(me.nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.show(19)),
                ),
                Text('${me.score} pt', style: AppText.body(14)),
                BetLamp(me),
              ],
            ),
          ),
          if (isOnTurn(me) && deadline != null && length != null)
            Positioned(left: 0, right: 0, bottom: 0, child: TurnClock(deadline: deadline, length: length)),
        ],
      ),
    );
  }
}
