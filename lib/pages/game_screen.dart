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
import '../model/special_card.dart';
import '../state/match_controller.dart';
import '../state/pace.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/game_widgets.dart';
import '../ui/suits.dart';
import '../ui/theme.dart';
import 'game/bet_panel.dart';
import 'game/game_top_bar.dart';
import 'game/hand_fan.dart';
import 'game/lift_doors.dart';
import 'game/opponent_tile.dart';
import 'game/seating.dart';
import 'game/special_cards.dart';
import 'game/special_sheet.dart';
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
        if (match.specialInUse case final used?)
          Positioned.fill(
            child: SpecialAnnouncement(key: ValueKey(used), used: used, game: game, me: me, mascots: mascots),
          )
        else if (match.shownHand case final hand?)
          Positioned.fill(
            child: ShownHandView(key: ValueKey(hand), hand: hand, onClose: match.closeShownHand),
          ),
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

class _TableState extends State<_Table> with SingleTickerProviderStateMixin {
  CardGame? _lifted;

  // The time to use a special card when asked for one, from 1 to 0. A clock, not a decoration: it keeps its pace even
  // with animations turned off
  late final AnimationController _timeLeft;

  // The match changes in place, so what was asked at the last update is remembered here
  bool _wasAsked = false;

  Game get game => widget.game;
  MySelfPlayer get me => widget.me;

  bool get _canPlay => me.playerState == PlayerState.PUT;

  bool get _asked => me.playerState == PlayerState.SPECIAL || me.playerState == PlayerState.GIVE;

  @override
  void initState() {
    super.initState();
    _timeLeft = AnimationController(vsync: this, animationBehavior: AnimationBehavior.preserve)
      ..addStatusListener((status) {
        if (status.isDismissed && _asked) widget.match.passSpecialCard();
      });
    _startClock();
  }

  @override
  void dispose() {
    _timeLeft.dispose();
    super.dispose();
  }

  void _startClock() {
    if (_asked && !_wasAsked) {
      final time =
          me.playerState == PlayerState.SPECIAL ? Pace.beforeBets : Pace.giveTrick(tooMany: me.roundsWon > me.bet);
      _timeLeft
        ..duration = time
        ..value = 1
        ..reverse();
    }
    _wasAsked = _asked;
  }

  Future<void> _openSpecial(HeldSpecial held) async {
    // Reading takes time: the clock waits
    _timeLeft.stop();
    final match = widget.match, navigator = Navigator.of(context);
    var usable = match.whyNotSpecial(held) == null;
    // Online the match does not wait forever, and may go on without the card
    void closeIfTooLate() {
      if (!usable || (match.game != null && match.whyNotSpecial(held) == null)) return;
      usable = false;
      navigator.pop();
    }

    match.addListener(closeIfTooLate);
    final move = await showSpecialSheet(context, match: match, mascots: widget.mascots, held: held, lifted: _lifted);
    match.removeListener(closeIfTooLate);
    if (!mounted) return;
    if (move != null) {
      widget.match.useSpecialCard(move);
    } else if (_asked) {
      _timeLeft.reverse();
    }
  }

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
    _startClock();
  }

  // Mirrors the server rule so the hand can dim cards you may not play
  bool _isPlayable(CardGame card) =>
      game.freePlayer == me || GameRules.isValidCard(leadCard: widget.match.leadCard, hand: me.handCards, card: card);

  void _explainBlocked() {
    final lead = widget.match.leadCard;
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
      Column(children: [_myTile(short: short), _hand(math.min(88, height * (short ? 0.104 : 0.11)))]),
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
                _myTile(short: true),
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
          : me.playerState == PlayerState.SPECIAL
              ? BeforeBetsPanel(timeLeft: _timeLeft, onPass: widget.match.passSpecialCard)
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

  Widget _myTile({required bool short}) {
    final deadline = me.turnDeadline, length = me.turnLength;
    return InkBox(
      drop: 3,
      clip: true,
      child: Stack(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(4, 4, 7, 6),
            child: Row(
              spacing: 8,
              children: [
                PlayerAvatar(
                  player: me,
                  mascot: widget.mascots[me.nickname] ?? Seed.COINS,
                  mood: moodOf(me, trickWinner: game.trickWinner),
                  size: short ? 38 : 46,
                ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(me.nickname, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppText.show(19)),
                      Text('${me.score} pt', style: AppText.body(14, height: 1.1)),
                    ],
                  ),
                ),
                BetLamp(me),
                for (final held in me.specials)
                  SpecialButton(
                    held: held,
                    ready: widget.match.whyNotSpecial(held) == null,
                    width: short ? 38 : 46,
                    onTap: () => _openSpecial(held),
                  ),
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
