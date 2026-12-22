import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/card_game.dart';
import '../../model/seed.dart';
import '../../model/special_card.dart';
import '../../state/app_controller.dart';
import '../../state/match_controller.dart';
import '../../state/progress.dart';
import '../../state/session_controller.dart';
import '../../state/settings.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/game_widgets.dart';
import '../../ui/mascot.dart';
import '../../ui/sounds.dart';
import '../../ui/special_card_view.dart';
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import '../rules_sheet.dart';
import 'delivery.dart';
import 'goods_lift.dart';
import 'mascot_lift.dart';
import 'menu_layout.dart';
import 'mode_sheet.dart';

/// The home: the player's mascot in the lift, the goods lift beside it, and the match to play.
class HomePage extends StatelessWidget {
  final VoidCallback onPalace;
  final VoidCallback onCollection;
  final void Function(Delivery delivery) onDelivery;

  const HomePage({super.key, required this.onPalace, required this.onCollection, required this.onDelivery});

  // The least the page needs to show the lift too; on shorter screens it scrolls
  static const _minHeight = 500.0;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final screen = constraints.biggest;
          // Phones held sideways and wide, short windows: the lift beside the choices
          final sideBySide = screen.width >= 700 && screen.height < 600;
          final compact = screen.height < 630;
          final lift = MascotLift(
            compact: compact,
            left: _Rail(compact: compact, onCollection: onCollection),
            right: Padding(
              padding: EdgeInsets.only(top: compact ? 12 : 26, bottom: 14),
              child: GoodsLift(onTap: () => _openLift(context)),
            ),
          );
          final top = _TopRow(height: compact ? 46 : 52, onPalace: onPalace);
          return SingleChildScrollView(
            child: SizedBox(
              height: math.max(screen.height, sideBySide ? 290 : _minHeight),
              child: ContentWidth(
                maxWidth: sideBySide ? 860 : 440,
                child: Padding(
                  // The open tab rises over the bottom of the page
                  padding: EdgeInsets.fromLTRB(12, 12, 12, sideBySide ? 20 : 30),
                  child: sideBySide
                      ? Row(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 24,
                          children: [
                            Expanded(child: lift),
                            Expanded(
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [top, const _Choices()],
                              ),
                            ),
                          ],
                        )
                      : Column(
                          children: [
                            top,
                            SizedBox(height: compact ? 10 : 16),
                            Expanded(child: lift),
                            SizedBox(height: compact ? 10 : 20),
                            const _Choices(),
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

  // A load at the top is opened at once; otherwise the player sees them all, and may send one up
  Future<void> _openLift(BuildContext context) async {
    final progress = context.read<Progress>(), sounds = context.read<Sounds>();
    final climbing = progress.climbing;
    final load = climbing != null && progress.hasArrived(climbing) ? climbing : await showLoadsSheet(context);
    if (load == null || !context.mounted) return;
    if (load.onLift) {
      final delivery = await openLoad(progress, load);
      if (delivery != null) onDelivery(delivery);
    } else if (await progress.sendUp(load) != null && context.mounted) {
      sounds.play(Sound.ride);
      ToastHost.show(context, '${load.kind.label} in salita: ${load.kind.hours} ore');
    }
  }
}

/// Who is playing, and what they have won.
class _TopRow extends StatelessWidget {
  final double height;
  final VoidCallback onPalace;

  const _TopRow({required this.height, required this.onPalace});

  @override
  Widget build(BuildContext context) {
    final mascot = context.select<Settings, Seed>((s) => s.mascot);
    final nickname = context.select<SessionController, String?>((s) => s.nickname);
    final progress = context.watch<Progress>();
    return SizedBox(
      height: height,
      child: Row(
        spacing: 8,
        children: [
          Expanded(
            child: SizedBox.expand(
              child: InkBox(
                light: 3,
                lightColor: const Color(0x26FFFFFF),
                drop: 4,
                padding: const EdgeInsets.fromLTRB(3, 0, 6, 0),
                child: Row(
                  spacing: 7,
                  children: [
                    MascotAvatar(mascot, size: height - 12),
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
          Pill(
            icon: GameIcon.trophy,
            text: '${progress.trophies}',
            semanticLabel: '${progress.trophies} trofei, apri il palazzo',
            height: height,
            news: progress.hasGifts,
            onTap: onPalace,
          ),
          CoinsPill(progress.coins, height: height),
        ],
      ),
    );
  }
}

/// Beside the lift: the rules, the sound, the special cards to bring, and the way out (only for email accounts: an
/// anonymous profile is never signed out of).
class _Rail extends StatelessWidget {
  final bool compact;
  final VoidCallback onCollection;

  const _Rail({required this.compact, required this.onCollection});

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    final deck = context.watch<Progress>().deck;
    final canSignOut = context.select<SessionController, bool>((s) => s.canSignOut);
    final size = compact ? 42.0 : 48.0;
    return Column(
      children: [
        SizedBox(height: compact ? 12 : 26),
        SquareButton(text: '?', tooltip: 'Come si gioca', size: size, onPressed: () => showRulesSheet(context)),
        const SizedBox(height: 9),
        SquareButton(
          icon: settings.sound ? Icons.volume_up_rounded : Icons.volume_off_rounded,
          tooltip: settings.sound ? 'Spegni i suoni' : 'Accendi i suoni',
          size: size,
          onPressed: () => settings.sound = !settings.sound,
        ),
        if (canSignOut) ...[
          const SizedBox(height: 9),
          SquareButton(
            icon: Icons.logout_rounded,
            tooltip: 'Esci',
            size: size,
            onPressed: context.read<SessionController>().logOut,
          ),
        ],
        const SizedBox(height: 9),
        Expanded(
          child: settings.specialCards
              ? LayoutBuilder(
                  // On the shortest screens they would be too small to tell what they are
                  builder: (context, constraints) => constraints.maxHeight < 70
                      ? const SizedBox()
                      : FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.bottomCenter,
                          child: Tappable(
                            label:
                                'Il tuo mazzo: ${deck.isEmpty ? 'vuoto' : deck.map((card) => card.label).join(' e ')}',
                            onTap: onCollection,
                            child: Column(
                              spacing: 8,
                              children: [
                                for (var i = 0; i < Progress.deckSize; i++)
                                  i < deck.length
                                      ? SpecialCardView(deck[i], width: 52, mini: true)
                                      : const EmptySlot(width: 52, mini: true),
                              ],
                            ),
                          ),
                        ),
                )
              : const SizedBox(),
        ),
        const SizedBox(height: 16),
      ],
    );
  }
}

/// Against whom, with or without special cards, and go.
class _Choices extends StatelessWidget {
  const _Choices();

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<Settings>();
    final deck = settings.specialCards ? context.watch<Progress>().deck : null;
    // Creating the profile and connecting before the first online match
    final joining = context.select<AppController, bool>((app) => app.joining);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: SegmentedSwitch<bool>(
                values: const [false, true],
                selected: settings.online,
                label: (online) => online ? 'Online' : 'Offline',
                // Where trophies are won
                icon: (online) => online ? GameIcon.trophy : null,
                onChanged: (online) => settings.online = online,
              ),
            ),
            CountPicker(
              values: const [2, 3, 4],
              selected: settings.players,
              unit: 'giocatori',
              onChanged: (players) => settings.players = players,
            ),
          ],
        ),
        Row(
          spacing: 12,
          children: [
            Expanded(flex: 42, child: _ModeButton(special: settings.specialCards)),
            Expanded(
              flex: 55,
              child: AppButton(
                label: 'GIOCA',
                big: true,
                loading: settings.online && joining,
                onPressed: () => settings.online
                    ? context.read<AppController>().playOnline(players: settings.players, deck: deck)
                    : context.read<MatchController>().playOffline(bots: settings.players - 1, deck: deck),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ModeButton extends StatelessWidget {
  final bool special;

  const _ModeButton({required this.special});

  @override
  Widget build(BuildContext context) {
    final name = special ? 'Speciale' : 'Classica';
    final first = context.select<Progress, SpecialCard>((p) => modeCards(p.deck).first);
    return ChunkyButton(
      color: special ? ButtonColor.special : ButtonColor.classic,
      height: 76,
      border: 4,
      radius: 18,
      semanticLabel: 'Modalità $name, cambia',
      padding: const EdgeInsets.symmetric(horizontal: 8),
      onPressed: () async {
        final settings = context.read<Settings>(), sounds = context.read<Sounds>();
        final chosen = await showModeSheet(context, special: special, deck: context.read<Progress>().deck);
        if (chosen == null) return;
        settings.specialCards = chosen;
        sounds.play(Sound.bell);
      },
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 9,
          children: [
            special
                ? SpecialCardView(first, width: 42, mini: true)
                : const PlayingCard(card: CardGame(Seed.COINS, 1), width: 32),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const OutlinedText('Modalità', size: 14, stroke: 4),
                OutlinedText(name, size: 20),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
