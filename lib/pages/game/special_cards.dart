import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../message/shown_hand.dart';
import '../../message/special_card_used.dart';
import '../../model/game.dart';
import '../../model/player.dart';
import '../../model/seed.dart';
import '../../model/special_card.dart';
import '../../state/pace.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/game_widgets.dart';
import '../../ui/mascot.dart';
import '../../ui/sounds.dart';
import '../../ui/special_card_view.dart';
import '../../ui/suits.dart';
import '../../ui/theme.dart';

/// One of your special cards at the table: it glows when it can be used, and recharges after.
class SpecialButton extends StatelessWidget {
  final HeldSpecial held;
  final bool ready;
  final double width;
  final VoidCallback onTap;

  const SpecialButton({
    super.key,
    required this.held,
    required this.ready,
    required this.width,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    Widget card = ChargingCard(held, width: width);
    if (ready) {
      card = Bobbing(
        duration: const Duration(milliseconds: 550),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.vertical(
              top: Radius.elliptical(width / 2, width * 0.48),
              bottom: const Radius.circular(8),
            ),
            boxShadow: const [BoxShadow(color: AppColors.gold, spreadRadius: 3)],
          ),
          child: card,
        ),
      );
    }
    return Tappable(
      label: held.isCharged
          ? '${held.card.label}${ready ? ', puoi usarla' : ''}'
          : '${held.card.label}, si ricarica tra ${held.wait} piani',
      onTap: onTap,
      child: card,
    );
  }
}

/// How many special cards an opponent has charged: which ones stays a secret.
class ChargedMarks extends StatelessWidget {
  final Player player;

  const ChargedMarks(this.player, {super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${player.specialsCharged} carte speciali cariche',
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          for (var i = 0; i < player.specialCount; i++)
            Container(
              width: 10,
              height: 12,
              decoration: BoxDecoration(
                color: i < player.specialsCharged ? Rarity.epic.tones.$1 : const Color(0xFF6B76B5),
                border: Border.all(color: AppColors.ink, width: 2),
                borderRadius: const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(2)),
              ),
            ),
        ],
      ),
    );
  }
}

/// The portrait of a player, with the special card acting on their points.
class PlayerAvatar extends StatelessWidget {
  final Player player;
  final Seed mascot;
  final Mood mood;
  final double size;
  final bool faded;

  const PlayerAvatar({
    super.key,
    required this.player,
    required this.mascot,
    required this.mood,
    this.size = 40,
    this.faded = false,
  });

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        MascotAvatar(mascot, mood: mood, size: size, faded: faded),
        if (player.effect case final effect?)
          Positioned(
            right: -7,
            bottom: -4,
            child: Semantics(
              label: effect.label,
              child: Container(
                width: 25,
                height: 25,
                padding: const EdgeInsets.all(2),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white,
                  border: Border.all(color: AppColors.ink, width: 2),
                ),
                child: Drawing.special(effect),
              ),
            ),
          ),
      ],
    );
  }
}

/// The light plate things are asked on, over the table.
class TablePlate extends StatelessWidget {
  final List<Widget> children;

  const TablePlate({super.key, required this.children});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(6, 4, 6, 9),
      child: SizedBox(
        width: 316,
        child: PopIn(
          child: InkBox(
            gradient: const LinearGradient(
              colors: [Color(0xFFDFE5F7), Color(0xFFAAB6DE)],
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
            ),
            border: 4,
            radius: 20,
            light: 3,
            lightColor: Colors.white,
            drop: 5,
            padding: const EdgeInsets.fromLTRB(10, 9, 10, 12),
            child: Column(mainAxisSize: MainAxisSize.min, children: children),
          ),
        ),
      ),
    );
  }
}

/// A last chance to use a special card before the bets start, while [timeLeft] goes from 1 to 0.
class BeforeBetsPanel extends StatelessWidget {
  final Animation<double> timeLeft;
  final VoidCallback onPass;

  const BeforeBetsPanel({super.key, required this.timeLeft, required this.onPass});

  @override
  Widget build(BuildContext context) {
    return TablePlate(
      children: [
        Text('Prima delle scommesse', style: AppText.show(22, color: AppColors.ink)),
        const SizedBox(height: 2),
        Text(
          'Tocca una carta speciale qui sotto, oppure passa.',
          textAlign: TextAlign.center,
          style: AppText.body(14, color: AppColors.ink, height: 1.25),
        ),
        const SizedBox(height: 9),
        AnimatedBuilder(animation: timeLeft, builder: (context, _) => ProgressBar(timeLeft.value)),
        const SizedBox(height: 11),
        AppButton(label: 'Passa', color: ButtonColor.blue, onPressed: onPass),
      ],
    );
  }
}

/// Someone uses a special card: it slams in the middle of the screen, over everything, with what it does.
class SpecialAnnouncement extends StatefulWidget {
  final SpecialCardUsed used;
  final Game game;
  final Player me;
  final Map<String, Seed> mascots;

  const SpecialAnnouncement({
    super.key,
    required this.used,
    required this.game,
    required this.me,
    required this.mascots,
  });

  @override
  State<SpecialAnnouncement> createState() => _SpecialAnnouncementState();
}

class _SpecialAnnouncementState extends State<SpecialAnnouncement> {
  SpecialCardUsed get used => widget.used;

  @override
  void initState() {
    super.initState();
    context.read<Sounds>().play(Sound.special);
  }

  String get _line {
    final mine = used.nickname == widget.me.nickname;
    final onMe = used.target == widget.me.nickname;
    final target = onMe ? 'te' : used.target;
    return switch (used.card) {
      SpecialCard.doubleRide => 'Punti doppi in questa mano',
      SpecialCard.brake => mine ? 'Se sbagli non perdi punti' : 'Se sbaglia non perde punti',
      SpecialCard.swap => 'Mani scambiate con $target',
      SpecialCard.newBriscola => 'Ora comanda ${used.briscola?.label ?? 'un altro seme'}',
      SpecialCard.outOfOrder => onMe ? 'Non puoi dire ${used.bet}' : '$target non può dire ${used.bet}',
      SpecialCard.peephole => mine ? 'Sbirci le carte di $target' : 'Sbircia le carte di $target',
      SpecialCard.joker => used.into == null ? 'Una sua carta ha cambiato faccia' : 'Ora hai ${cardName(used.into!)}',
      SpecialCard.floorChange => 'Scommessa da ${widget.game.playerNamed(used.nickname)?.bet} a ${used.bet}',
      SpecialCard.stairs => mine ? 'Puoi giocare qualsiasi carta' : 'Può giocare qualsiasi carta',
      SpecialCard.afterYou => 'Presa ceduta a $target',
    };
  }

  @override
  Widget build(BuildContext context) {
    return AbsorbPointer(
      child: ColoredBox(
        color: AppColors.ink.withValues(alpha: 0.78),
        child: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Center(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Semantics(
                liveRegion: true,
                child: Column(
                  spacing: 14,
                  children: [
                    PopIn(
                      child: Row(
                        spacing: 10,
                        children: [
                          MascotAvatar(widget.mascots[used.nickname] ?? Seed.COINS, mood: Mood.happy, size: 54),
                          OutlinedText(used.nickname, size: 30, stroke: 6),
                        ],
                      ),
                    ),
                    TweenAnimationBuilder<double>(
                      tween: Tween(begin: 1, end: 0),
                      duration: const Duration(milliseconds: 320),
                      curve: const Cubic(0.3, 1.5, 0.6, 1),
                      builder: (context, t, child) => Transform.scale(
                        scale: 1 + 1.4 * t,
                        child: Transform.rotate(angle: 0.25 * t, child: child),
                      ),
                      child: SpecialCardView(used.card, width: 180, showLoad: false),
                    ),
                    PopIn(
                      child: SizedBox(
                        width: 340,
                        child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedText(_line, size: 24, stroke: 6)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An opponent's cards through the peephole, for a few seconds.
class ShownHandView extends StatefulWidget {
  final ShownHand hand;
  final VoidCallback onClose;

  const ShownHandView({super.key, required this.hand, required this.onClose});

  @override
  State<ShownHandView> createState() => _ShownHandViewState();
}

class _ShownHandViewState extends State<ShownHandView> with SingleTickerProviderStateMixin {
  // A clock, not a decoration: it keeps its pace even with animations turned off
  late final AnimationController _left;

  @override
  void initState() {
    super.initState();
    _left = AnimationController(
      vsync: this,
      value: 1,
      duration: Pace.shownHand,
      animationBehavior: AnimationBehavior.preserve,
    )
      ..addStatusListener((status) {
        if (status.isDismissed) widget.onClose();
      })
      ..reverse();
  }

  @override
  void dispose() {
    _left.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: ColoredBox(
        color: AppColors.ink.withValues(alpha: 0.75),
        child: SafeArea(
          minimum: const EdgeInsets.all(14),
          child: ContentWidth(
            maxWidth: 370,
            child: PopIn(
              child: PaperBox(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'Le carte di ${widget.hand.nickname}',
                      style: AppText.show(28, color: AppColors.ink, height: 1.05),
                    ),
                    const SizedBox(height: 14),
                    Wrap(
                      alignment: WrapAlignment.center,
                      spacing: 6,
                      runSpacing: 8,
                      children: [for (final card in widget.hand.cards) PlayingCard(card: card, width: 56)],
                    ),
                    const SizedBox(height: 14),
                    AnimatedBuilder(animation: _left, builder: (context, _) => ProgressBar(_left.value)),
                    const SizedBox(height: 12),
                    AppButton(label: 'Ho visto', color: ButtonColor.green, onPressed: widget.onClose),
                    const SizedBox(height: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
