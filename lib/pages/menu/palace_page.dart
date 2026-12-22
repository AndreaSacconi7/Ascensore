import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/load.dart';
import '../../model/seed.dart';
import '../../state/progress.dart';
import '../../state/settings.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/mascot.dart';
import '../../ui/sounds.dart';
import '../../ui/suits.dart';
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import 'delivery.dart';
import 'leaderboard_sheet.dart';

/// The building the trophies climb: one floor per threshold, each with a gift.
class PalacePage extends StatefulWidget {
  final VoidCallback onBack;
  final void Function(Delivery delivery) onDelivery;

  const PalacePage({super.key, required this.onBack, required this.onDelivery});

  @override
  State<PalacePage> createState() => _PalacePageState();
}

class _PalacePageState extends State<PalacePage> {
  static const _floorHeight = 86.0;
  static const _roofHeight = 26.0;

  ScrollController? _scroll;

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  Future<void> _claim(int floor) async {
    final gained = await context.read<Progress>().claim(floor);
    if (gained == null || !mounted) return;
    if (gained.cards.firstOrNull case final first?) {
      widget.onDelivery(Delivery(drawing: Drawing.special(first.card), title: 'Piano $floor', cards: gained.cards));
      return;
    }
    context.read<Sounds>().play(Sound.bell);
    ToastHost.show(
      context,
      gained.load == null ? '+${gained.coins} denari' : '${gained.load!.label} ricevuto: fallo salire dalla home',
    );
  }

  Future<void> _showLeaderboard() async {
    final leaderboard = await context.read<Progress>().leaderboard();
    if (leaderboard != null && mounted) await showLeaderboardSheet(context, leaderboard);
  }

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<Progress>();
    final mascot = context.select<Settings, Seed>((s) => s.mascot);
    final floor = progress.floor;
    final next = floor < palaceFloors.length ? palaceFloors[floor] : null;
    return SafeArea(
      bottom: false,
      child: ContentWidth(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      SquareButton(
                        icon: Icons.play_arrow_rounded,
                        iconScale: 0.8,
                        mirrored: true,
                        tooltip: 'Torna alla home',
                        onPressed: widget.onBack,
                      ),
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text('Il palazzo', style: AppText.show(30)),
                        ),
                      ),
                      SquareButton(
                        icon: Icons.leaderboard_rounded,
                        tooltip: 'Classifica',
                        onPressed: _showLeaderboard,
                      ),
                      Pill(
                        icon: GameIcon.trophy,
                        text: '${progress.trophies}',
                        semanticLabel: '${progress.trophies} trofei',
                      ),
                    ],
                  ),
                  Text(
                    '${next == null ? 'Sei all\'ultimo piano!' : 'Ancora ${next.trophies - progress.trophies} trofei per '
                        'il piano ${floor + 1}.'} I trofei si vincono solo online e dal piano raggiunto non si scende.',
                    style: AppText.body(14, color: AppColors.soft),
                  ),
                ],
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // It opens on the player's floor
                  final above = _roofHeight + (palaceFloors.length - floor + 0.5) * _floorHeight;
                  final scroll = _scroll ??= ScrollController(
                    initialScrollOffset: (above - constraints.maxHeight / 2).clamp(0, double.infinity),
                  );
                  return SingleChildScrollView(
                    controller: scroll,
                    padding: const EdgeInsets.fromLTRB(10, 0, 10, 40),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Padding(padding: EdgeInsets.symmetric(horizontal: 4), child: Roof()),
                        for (var i = palaceFloors.length; i > 0; i--)
                          SizedBox(
                            height: _floorHeight,
                            child: _FloorRow(
                              number: i,
                              floor: palaceFloors[i - 1],
                              mascot: mascot,
                              reached: i <= floor,
                              isHere: i == floor,
                              onClaim: progress.canClaim(i) ? () => _claim(i) : null,
                              narrow: constraints.maxWidth < 360,
                            ),
                          ),
                        Container(
                          height: 12,
                          decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(6)),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _FloorRow extends StatelessWidget {
  final int number;
  final PalaceFloor floor;
  final Seed mascot;
  final bool reached;
  final bool isHere;
  final VoidCallback? onClaim;

  /// Everything closer together, on the smallest phones.
  final bool narrow;

  const _FloorRow({
    required this.number,
    required this.floor,
    required this.mascot,
    required this.reached,
    required this.isHere,
    required this.onClaim,
    required this.narrow,
  });

  @override
  Widget build(BuildContext context) {
    const wall = BorderSide(color: AppColors.ink, width: 4);
    final size = narrow ? 28.0 : 34.0, gap = narrow ? 4.0 : 7.0;
    final (gift, giftName) = switch (floor) {
      PalaceFloor(:final load?) => (Drawing.load(load, size: size), load.label),
      PalaceFloor(:final card?) => (Drawing.special(card, size: size), card.label),
      PalaceFloor(:final coins) when coins > 0 => (Drawing.icon(GameIcon.coin, size: size), '$coins'),
      _ => (null, 'Ingresso'),
    };
    return Container(
      margin: EdgeInsets.symmetric(horizontal: narrow ? 4 : 12),
      decoration: BoxDecoration(
        color: isHere ? AppColors.gold : (reached ? const Color(0xFFFFE9BD) : const Color(0xFF8C93C9)),
        border: const Border(left: wall, right: wall, bottom: wall),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: narrow ? 70 : 82,
            decoration: BoxDecoration(
              color: isHere ? mascot.wall : (reached ? const Color(0xFFF0CF8A) : const Color(0xFF6870AD)),
              border: const Border(right: wall),
            ),
            child: isHere
                ? Padding(padding: const EdgeInsets.all(2), child: Mascot(mascot, mood: Mood.happy))
                : _Windows(lit: reached),
          ),
          SizedBox(width: gap),
          SizedBox(
            width: narrow ? 46 : 52,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$number', style: AppText.show(30, color: AppColors.ink, height: 1)),
                FittedBox(
                  child: Row(
                    spacing: 2,
                    children: [
                      Drawing.icon(GameIcon.trophy, size: 16),
                      Text('${floor.trophies}', style: AppText.body(14, color: AppColors.ink)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: gap),
          if (gift != null) Center(child: gift),
          SizedBox(width: gap),
          Expanded(
            child: Align(
              alignment: Alignment.centerLeft,
              child: Text(giftName, maxLines: 3, style: AppText.show(15, color: AppColors.ink, height: 1.05)),
            ),
          ),
          SizedBox(width: gap),
          Center(
            child: onClaim != null
                ? SizedBox(
                    width: narrow ? 64 : 76,
                    child: AppButton(label: 'Ritira', color: ButtonColor.green, onPressed: onClaim))
                : number == 1
                    ? null
                    : reached
                        ? const InkTag('Preso')
                        : Drawing.icon(GameIcon.lock, size: 26),
          ),
          SizedBox(width: gap + 3),
        ],
      ),
    );
  }
}

/// Two arched windows, with somebody in on the floors already reached.
class _Windows extends StatelessWidget {
  final bool lit;

  const _Windows({required this.lit});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: 9,
      children: [
        for (var i = 0; i < 2; i++)
          Container(
            width: 24,
            height: 50,
            decoration: BoxDecoration(
              color: lit ? const Color(0xFFFFF3A8) : const Color(0xFF2A2070),
              border: Border.all(color: AppColors.ink, width: 3),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(12), bottom: Radius.circular(3)),
            ),
          ),
      ],
    );
  }
}
