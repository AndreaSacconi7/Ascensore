import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/game.dart';
import '../../model/game_rules.dart';
import '../../model/player.dart';
import '../../ui/components.dart';
import '../../ui/sounds.dart';
import '../../ui/theme.dart';

/// Your bet, on the button panel of the lift. It sits on the table itself, so your hand stays in view below it; the
/// number the last player may not say is out of order.
class BetPanel extends StatefulWidget {
  final Game game;
  final Player me;
  final void Function(int bet) onBet;
  final double buttonSize;

  const BetPanel({super.key, required this.game, required this.me, required this.onBet, this.buttonSize = 52});

  @override
  State<BetPanel> createState() => _BetPanelState();
}

class _BetPanelState extends State<BetPanel> {
  int? _bet;
  bool _sent = false;

  void _confirm() {
    final bet = _bet;
    if (bet == null) return;
    setState(() => _sent = true);
    widget.onBet(bet);
    // The panel disappears when the server accepts the bet; allow a retry if it does not
    Future<void>.delayed(const Duration(seconds: 4), () {
      if (mounted) setState(() => _sent = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final handSize = game.set;
    final forbidden = GameRules.forbiddenBet(
      playerOrder: game.playerOrder,
      myNickname: widget.me.nickname,
      cardsInHand: handSize,
    );
    final already = game.players.where((p) => p.hasBet).fold<int>(0, (sum, p) => sum + p.bet);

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
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('Quante prese farai?', style: AppText.show(22, color: AppColors.ink)),
                const SizedBox(height: 2),
                Text(
                  forbidden == null
                      ? 'Già scommesse: $already su $handSize'
                      : 'Sei l\'ultimo: il $forbidden è fuori servizio',
                  textAlign: TextAlign.center,
                  style: AppText.body(14, color: AppColors.ink, height: 1.25),
                ),
                const SizedBox(height: 8),
                Wrap(
                  alignment: WrapAlignment.center,
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (var value = 0; value <= handSize; value++)
                      _FloorButton(
                        value: value,
                        size: widget.buttonSize,
                        selected: _bet == value,
                        outOfOrder: value == forbidden,
                        onTap: _sent || value == forbidden
                            ? null
                            : () {
                                context.read<Sounds>().play(Sound.tap);
                                setState(() => _bet = value);
                              },
                      ),
                  ],
                ),
                const SizedBox(height: 11),
                AppButton(
                  label: _bet == null ? 'Scegli un numero' : 'Conferma $_bet',
                  color: ButtonColor.green,
                  loading: _sent,
                  onPressed: _bet == null ? null : _confirm,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A round button of the lift. Out of order, it is greyed and taped over.
class _FloorButton extends StatelessWidget {
  final int value;
  final double size;
  final bool selected;
  final bool outOfOrder;
  final VoidCallback? onTap;

  const _FloorButton({
    required this.value,
    required this.size,
    required this.selected,
    required this.outOfOrder,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      enabled: onTap != null,
      label: outOfOrder ? '$value, fuori servizio' : '$value',
      excludeSemantics: true,
      onTap: onTap,
      child: MouseRegion(
        cursor: outOfOrder ? SystemMouseCursors.forbidden : SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: SizedBox.square(
            dimension: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                if (selected)
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(color: AppColors.ink, spreadRadius: 6),
                          BoxShadow(color: Colors.white, spreadRadius: 4),
                        ],
                      ),
                    ),
                  ),
                Positioned.fill(
                  child: InkBox(
                    color: outOfOrder ? const Color(0xFF8D96BB) : (selected ? AppColors.gold : const Color(0xFFFFFDF4)),
                    radius: size / 2,
                    base: selected || outOfOrder ? 0 : 4,
                    baseColor: const Color(0xFFCFC8AC),
                    drop: selected ? 0 : 3,
                    child: Center(
                      child: Text(
                        '$value',
                        textScaler: TextScaler.noScaling,
                        style: AppText.show(size * 0.46, color: outOfOrder ? const Color(0xFF59618A) : AppColors.ink),
                      ),
                    ),
                  ),
                ),
                if (outOfOrder)
                  Positioned(
                    left: -7,
                    right: -7,
                    top: size / 2 - 6,
                    height: 12,
                    child: Transform.rotate(
                      angle: -24 * math.pi / 180,
                      child: const CustomPaint(painter: _TapePainter()),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Yellow and black warning tape.
class _TapePainter extends CustomPainter {
  const _TapePainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    canvas
      ..save()
      ..clipRect(rect)
      ..drawRect(rect, Paint()..color = AppColors.gold);
    final stripe = Paint()
      ..color = AppColors.ink
      ..strokeWidth = 6;
    for (var x = -size.height; x < size.width + size.height; x += 13) {
      canvas.drawLine(Offset(x, size.height + 2), Offset(x + size.height * 0.7, -2), stripe);
    }
    canvas
      ..restore()
      ..drawRect(
        rect.deflate(1),
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2
          ..color = AppColors.ink,
      );
  }

  @override
  bool shouldRepaint(_TapePainter old) => false;
}
