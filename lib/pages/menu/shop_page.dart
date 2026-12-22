import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/load.dart';
import '../../model/special_card.dart';
import '../../network/server_link.dart';
import '../../state/app_controller.dart';
import '../../state/progress.dart';
import '../../state/session_controller.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/sounds.dart';
import '../../ui/special_card_view.dart';
import '../../ui/theme.dart';
import '../../ui/toast.dart';
import 'collection_page.dart';
import 'delivery.dart';
import 'goods_lift.dart';
import 'menu_layout.dart';

/// The porter's desk: three cards that change every day, and loads for the goods lift.
class ShopPage extends StatelessWidget {
  final void Function(Delivery delivery) onDelivery;

  const ShopPage({super.key, required this.onDelivery});

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<Progress>();

    Future<void> buyCard(SpecialCard card) async {
      final gained = await progress.buyCard(card);
      if (gained != null) {
        onDelivery(Delivery(drawing: Drawing.special(card), title: 'Consegnata!', cards: gained.cards));
      }
    }

    Future<void> buyLoad(LoadKind kind) async {
      if (await progress.buyLoad(kind) == null || !context.mounted) return;
      context.read<Sounds>().play(Sound.bell);
      ToastHost.show(context, '${kind.label} comprato: fallo salire dalla home');
    }

    Widget price(int coins, VoidCallback onPressed) => AppButton(
          label: '$coins',
          icon: GameIcon.coin,
          semanticLabel: 'Compra per $coins denari',
          color: progress.coins >= coins ? ButtonColor.green : ButtonColor.blue,
          onPressed: onPressed,
        );

    return Column(
      children: [
        const _Awning(),
        Expanded(
          child: MenuLayout(
            title: 'Portineria',
            trailing: CoinsPill(progress.coins),
            children: [
              const MenuHeading('Arrivi di oggi'),
              if (progress.shopCards.isEmpty)
                const _Closed()
              else
                ThreeColumns(
                  builder: (context, width) => [
                    for (final card in progress.shopCards)
                      Column(
                        spacing: 11,
                        children: [
                          Tappable(
                            label: '${card.label}, ${card.rarity.label}',
                            onTap: () => showCardSheet(context, card),
                            child: SpecialCardView(card, width: width),
                          ),
                          if (progress.owned.contains(card))
                            const SizedBox(height: 50, child: Center(child: InkTag('Ce l\'hai')))
                          else
                            price(card.rarity.price, () => buyCard(card)),
                        ],
                      ),
                  ],
                ),
              const SizedBox(height: 18),
              const MenuHeading('Carichi per il montacarichi'),
              ThreeColumns(
                builder: (context, width) => [
                  for (final kind in LoadKind.values)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 11,
                      children: [_Crate(kind, width: width), price(kind.price, () => buyLoad(kind))],
                    ),
                ],
              ),
              const SizedBox(height: 18),
              AppButton(
                label: 'Cosa può uscire',
                color: ButtonColor.blue,
                onPressed: () => showPaper<void>(
                  context,
                  label: 'Cosa può uscire',
                  builder: (context) => const Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [PaperTitle('Cosa può uscire'), OddsTable()],
                  ),
                ),
              ),
              const SizedBox(height: 16),
              const MenuNote(
                'I denari si vincono solo online: ${Progress.exactBetCoins} per ogni scommessa centrata, '
                '${Progress.winCoins} per ogni vittoria.',
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// In the place of today's cards, for a player the server has never met.
class _Closed extends StatelessWidget {
  const _Closed();

  @override
  Widget build(BuildContext context) {
    final connecting = context.select<SessionController, bool>((s) => s.linkState != LinkState.closed);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        const MenuNote('Le carte in vendita cambiano ogni giorno. Vai online per vedere le tue e per comprare.'),
        AppButton(label: 'Vai online', loading: connecting, onPressed: context.read<AppController>().goOnline),
      ],
    );
  }
}

class _Crate extends StatelessWidget {
  final LoadKind kind;
  final double width;

  const _Crate(this.kind, {required this.width});

  @override
  Widget build(BuildContext context) {
    return InkBox(
      border: 4,
      radius: 16,
      drop: 4,
      padding: const EdgeInsets.fromLTRB(4, 8, 4, 9),
      child: Column(
        children: [
          Drawing.load(kind, size: width * 0.55),
          const SizedBox(height: 5),
          FittedBox(fit: BoxFit.scaleDown, child: Text(kind.label, style: AppText.show(18))),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${kind.cards == 1 ? '1 carta' : '${kind.cards} carte'}, ${kind.hours} ore',
              style: AppText.body(13, height: 1.2),
            ),
          ),
        ],
      ),
    );
  }
}

/// The striped awning over the shop, up to the edge of the screen.
class _Awning extends StatelessWidget {
  const _Awning();

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44 + MediaQuery.paddingOf(context).top,
      child: const CustomPaint(painter: _AwningPainter(), size: Size.infinite),
    );
  }
}

class _AwningPainter extends CustomPainter {
  const _AwningPainter();

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawPaint(Paint()..color = Colors.white);
    for (var x = 0.0; x < size.width; x += 68) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 34, size.height), Paint()..color = AppColors.red);
    }
    canvas
      ..drawRect(Rect.fromLTWH(0, size.height - 12, size.width, 8), Paint()..color = const Color(0x30120B3A))
      ..drawRect(Rect.fromLTWH(0, size.height - 4, size.width, 4), Paint()..color = AppColors.ink);
  }

  @override
  bool shouldRepaint(_AwningPainter old) => false;
}
