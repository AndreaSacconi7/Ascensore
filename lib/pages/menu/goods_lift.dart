import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../model/load.dart';
import '../../model/special_card.dart';
import '../../state/progress.dart';
import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/theme.dart';
import 'delivery.dart';

/// Rebuilds every second, for what moves with the clock.
class EverySecond extends StatefulWidget {
  final WidgetBuilder builder;

  const EverySecond({super.key, required this.builder});

  @override
  State<EverySecond> createState() => _EverySecondState();
}

class _EverySecondState extends State<EverySecond> {
  late final Timer _timer = Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _timer;
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(context);
}

/// "3h 05m", or "12 min" in the last hour.
String _timeLeft(Progress progress, Load load) {
  final minutes = (load.timeLeftAt(progress.now()).inSeconds / 60).ceil();
  return minutes >= 60 ? '${minutes ~/ 60}h ${'${minutes % 60}'.padLeft(2, '0')}m' : '$minutes min';
}

/// Takes what is in [load], to be delivered; null if the server says no.
Future<Delivery?> openLoad(Progress progress, Load load) async {
  final contents = await progress.openLoad(load);
  if (contents == null) return null;
  return Delivery(
    drawing: Drawing.load(load.kind),
    title: load.kind.label,
    cards: contents.cards,
    coins: contents.coins,
  );
}

/// The goods lift beside the main one: the load chosen by the player climbs it a floor an hour.
class GoodsLift extends StatelessWidget {
  final VoidCallback onTap;

  const GoodsLift({super.key, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final progress = context.watch<Progress>();
    final climbing = progress.climbing, waiting = progress.loads.length;
    return EverySecond(
      builder: (context) {
        final arrived = climbing != null && progress.hasArrived(climbing);
        final (label, plate) = switch (climbing) {
          null when waiting == 0 => ('vuoto', AppColors.ink),
          null => ('Scegli', AppColors.gold),
          _ when arrived => ('Apri!', AppColors.green),
          final load => (_timeLeft(progress, load), AppColors.ink),
        };
        final shown = climbing ?? progress.loads.firstOrNull;
        return Tappable(
          label: switch (climbing) {
            null => 'Montacarichi fermo, ${waiting == 0 ? 'nessun carico' : '$waiting da far salire'}',
            final load => 'Montacarichi: ${load.kind.label}, ${arrived ? 'da aprire' : 'in salita'}',
          },
          onTap: onTap,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 6,
            children: [
              Expanded(
                child: CustomPaint(
                  painter: _WellPainter(floors: climbing?.kind.hours ?? 4, lit: arrived),
                  child: shown == null
                      ? const SizedBox.expand()
                      : LayoutBuilder(
                          builder: (context, constraints) {
                            final climb = climbing == null ? 0.0 : progress.climbOf(climbing);
                            final top = (constraints.maxHeight - 70) * (1 - climb) + 14;
                            final crate = SizedBox.square(
                              dimension: constraints.maxWidth - 18,
                              child: Drawing.load(shown.kind),
                            );
                            return Stack(
                              children: [
                                if (climbing != null)
                                  Positioned(
                                    top: 4,
                                    height: top + 6,
                                    left: 0,
                                    right: 0,
                                    child: const Center(
                                      child: SizedBox(
                                        width: 4,
                                        height: double.infinity,
                                        child: ColoredBox(color: Color(0xFFFFE468)),
                                      ),
                                    ),
                                  ),
                                Positioned(
                                  top: top,
                                  left: 9,
                                  child: arrived
                                      ? Bobbing(duration: const Duration(milliseconds: 500), child: crate)
                                      : crate,
                                ),
                              ],
                            );
                          },
                        ),
                ),
              ),
              Container(
                height: 27,
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 3),
                decoration: BoxDecoration(
                  color: plate,
                  borderRadius: BorderRadius.circular(9),
                  border: Border.all(color: AppColors.ink, width: 3),
                ),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: AppText.show(15, color: plate == AppColors.ink ? Colors.white : AppColors.ink),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// The shaft of the goods lift, a line for every floor.
class _WellPainter extends CustomPainter {
  final int floors;
  final bool lit;

  const _WellPainter({required this.floors, required this.lit});

  @override
  void paint(Canvas canvas, Size size) {
    const top = Radius.circular(30), bottom = Radius.circular(8);
    final ink = Paint()..color = AppColors.ink;
    final outer = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: top,
      topRight: top,
      bottomLeft: bottom,
      bottomRight: bottom,
    ).scaleRadii();
    final inner = outer.deflate(4);
    canvas
      ..drawRRect(outer, ink)
      ..save()
      ..clipRRect(inner)
      ..drawPaint(Paint()..color = lit ? AppColors.amber : const Color(0xFF3A2A92));
    for (var i = 1; i < floors; i++) {
      canvas.drawRect(Rect.fromLTWH(0, inner.bottom - inner.height * i / floors, size.width, 3), ink);
    }
    canvas
      ..restore()
      ..drawDRRect(inner, inner.deflate(4), Paint()..color = AppColors.amber);
  }

  @override
  bool shouldRepaint(_WellPainter old) => old.floors != floors || old.lit != lit;
}

/// The loads of the player, and what may be inside. Gives back the one to send up or, if it has arrived, to open.
Future<Load?> showLoadsSheet(BuildContext context) => showPaper<Load>(
      context,
      label: 'Montacarichi',
      builder: (context) {
        final progress = context.watch<Progress>();
        final climbing = progress.climbing;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PaperTitle('Montacarichi'),
            Text(
              climbing != null
                  ? 'Porta un carico alla volta e sale di un piano all\'ora, anche ad app chiusa.'
                  : progress.loads.isNotEmpty
                      ? 'Quale carico fai salire? Ne porta uno alla volta, un piano all\'ora.'
                      : 'Vinci una partita online o passa dallo shop per avere un carico. Sale di un piano all\'ora e '
                          'in cima si apre.',
            ),
            if (climbing != null) EverySecond(builder: (context) => _LoadRow(climbing)),
            for (final load in progress.loads)
              if (load != climbing) _LoadRow(load),
            const PaperHeading('Cosa può uscire'),
            const OddsTable(),
          ],
        );
      },
    );

class _LoadRow extends StatelessWidget {
  final Load load;

  const _LoadRow(this.load);

  @override
  Widget build(BuildContext context) {
    final progress = context.read<Progress>();
    final arrived = progress.hasArrived(load);
    void choose() => Navigator.of(context).pop(load);
    final small = AppText.body(14, color: AppColors.ink);
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        spacing: 12,
        children: [
          Drawing.load(load.kind, size: 52),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(load.kind.label, style: AppText.show(19, color: AppColors.ink)),
                if (load.onLift) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: ProgressBar(progress.climbOf(load)),
                  ),
                  Text(arrived ? 'In cima!' : 'Arriva tra ${_timeLeft(progress, load)}', style: small),
                ] else
                  Text('${load.kind.hours} ore di salita', style: small),
              ],
            ),
          ),
          if (arrived)
            SizedBox(width: 84, child: AppButton(label: 'Apri', color: ButtonColor.green, onPressed: choose))
          else if (progress.climbing == null)
            SizedBox(width: 116, child: AppButton(label: 'Fai salire', color: ButtonColor.green, onPressed: choose))
          else if (!load.onLift)
            Text('In attesa', style: AppText.body(14, color: const Color(0xFF59618A))),
        ],
      ),
    );
  }
}

/// Chances of each rarity in every kind of load.
class OddsTable extends StatelessWidget {
  const OddsTable({super.key});

  @override
  Widget build(BuildContext context) {
    Widget cell(String text, {bool title = false}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 4),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: title ? AppText.show(16, color: AppColors.ink) : AppText.body(16, color: AppColors.ink, height: 1.2),
          ),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Table(
          defaultVerticalAlignment: TableCellVerticalAlignment.middle,
          columnWidths: const {0: FlexColumnWidth(1.1)},
          children: [
            TableRow(children: [
              const SizedBox(),
              for (final rarity in Rarity.values) cell(rarity.label, title: true),
            ]),
            for (final kind in LoadKind.values)
              TableRow(children: [
                cell(kind.label, title: true),
                for (final rarity in Rarity.values) cell('${kind.oddsOf(rarity)}%'),
              ]),
          ],
        ),
        const SizedBox(height: 8),
        const Text(
          'Il Baule contiene due carte, gli altri una. Escono prima le carte che ti mancano; un doppione diventa '
          'denari.',
        ),
      ],
    );
  }
}
