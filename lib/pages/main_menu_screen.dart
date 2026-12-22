import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/progress.dart';
import '../ui/components.dart';
import '../ui/drawings.dart';
import '../ui/sounds.dart';
import '../ui/theme.dart';
import 'menu/collection_page.dart';
import 'menu/delivery.dart';
import 'menu/home_page.dart';
import 'menu/palace_page.dart';
import 'menu/shop_page.dart';

enum _Tab {
  shop('Shop', GameIcon.shop),
  home('Home', GameIcon.home),
  collection('Collezione', GameIcon.collection);

  final String label;
  final GameIcon icon;

  const _Tab(this.label, this.icon);
}

/// The menu: home, shop and collection, with the bar to move between them. The building opens from the home.
class MainMenuScreen extends StatefulWidget {
  const MainMenuScreen({super.key});

  @override
  State<MainMenuScreen> createState() => _MainMenuScreenState();
}

class _MainMenuScreenState extends State<MainMenuScreen> {
  _Tab _tab = _Tab.home;
  bool _palace = false;
  Delivery? _delivery;

  // A load reaches the top by itself: the bell rings, and the home has something new
  late final Timer _clock;
  late bool _hadArrived = _hasArrived;

  bool get _hasArrived {
    final progress = context.read<Progress>(), climbing = progress.climbing;
    return climbing != null && progress.hasArrived(climbing);
  }

  @override
  void initState() {
    super.initState();
    _hadArrived;
    _clock = Timer.periodic(const Duration(seconds: 1), (_) {
      context.read<Progress>().refreshShop();
      final arrived = _hasArrived;
      if (arrived == _hadArrived) return;
      if (arrived) context.read<Sounds>().play(Sound.bell);
      setState(() => _hadArrived = arrived);
    });
  }

  @override
  void dispose() {
    _clock.cancel();
    super.dispose();
  }

  void _open(_Tab tab, {bool palace = false}) {
    if (tab != _tab || palace != _palace) context.read<Sounds>().play(Sound.card);
    setState(() {
      _tab = tab;
      _palace = palace;
    });
  }

  // The server may answer after a match has taken the place of the menu
  void _deliver(Delivery delivery) {
    if (mounted) setState(() => _delivery = delivery);
  }

  @override
  Widget build(BuildContext context) {
    final hasNews = context.select<Progress, bool>((p) => p.hasNews);
    final atHome = _tab == _Tab.home && !_palace;
    // On a phone held sideways the bar takes one line
    final slim = MediaQuery.sizeOf(context).height < 480;
    final barHeight = (slim ? 46.0 : 70.0) + MediaQuery.paddingOf(context).bottom;
    return PopScope(
      canPop: atHome,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _open(_Tab.home);
      },
      child: Stack(
        children: [
          Positioned.fill(
            bottom: barHeight,
            child: switch (_tab) {
              _Tab.shop => ShopPage(onDelivery: _deliver),
              _Tab.collection => const CollectionPage(),
              _Tab.home when _palace => PalacePage(onBack: () => _open(_Tab.home), onDelivery: _deliver),
              _Tab.home => HomePage(
                  onPalace: () => _open(_Tab.home, palace: true),
                  onCollection: () => _open(_Tab.collection),
                  onDelivery: _deliver,
                ),
            },
          ),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: _Bar(selected: _tab, height: barHeight, slim: slim, homeNews: hasNews, onSelect: _open),
          ),
          if (_delivery case final delivery?)
            Positioned.fill(
              child: DeliveryView(
                key: ObjectKey(delivery),
                delivery: delivery,
                onDone: () => setState(() => _delivery = null),
              ),
            ),
        ],
      ),
    );
  }
}

/// The bar at the bottom: the open tab is a lift door that rises above it.
class _Bar extends StatelessWidget {
  final _Tab selected;
  final double height;
  final bool slim;
  final bool homeNews;
  final void Function(_Tab tab) onSelect;

  const _Bar({
    required this.selected,
    required this.height,
    required this.slim,
    required this.homeNews,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    final rise = slim ? 8.0 : 14.0;
    return Stack(
      children: [
        Positioned(left: 0, right: 0, bottom: 0, height: height, child: const ColoredBox(color: AppColors.ink)),
        SizedBox(
          height: height + rise,
          child: ContentWidth(
            child: Padding(
              padding: EdgeInsets.fromLTRB(8, 0, 8, MediaQuery.paddingOf(context).bottom),
              child: Row(
                spacing: 4,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final tab in _Tab.values)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(top: tab == selected ? 0 : rise),
                        child: _tab(tab),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _tab(_Tab tab) {
    final open = tab == selected;
    final news = tab == _Tab.home && homeNews;
    final icon = Stack(
      clipBehavior: Clip.none,
      children: [
        Drawing.icon(tab.icon, size: slim ? 24 : (open ? 38 : 32)),
        if (news) Positioned(right: slim ? -5 : -13, top: -5, child: const NewsDot()),
      ],
    );
    final label = Text(tab.label, style: AppText.show(15, color: open ? AppColors.ink : AppColors.faint));
    final content = Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Flex(
          direction: slim ? Axis.horizontal : Axis.vertical,
          spacing: slim ? 8 : 3,
          children: [icon, label],
        ),
      ),
    );
    return Tappable(
      label: '${tab.label}${news ? ', novità' : ''}',
      selected: open,
      onTap: () => onSelect(tab),
      child: open ? CustomPaint(painter: const _DoorTabPainter(), child: content) : content,
    );
  }
}

class _DoorTabPainter extends CustomPainter {
  const _DoorTabPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final radius = Radius.circular(math.min(40, size.height * 0.6));
    final outer = RRect.fromRectAndCorners(Offset.zero & size, topLeft: radius, topRight: radius);
    final inner = RRect.fromLTRBAndCorners(
      4,
      4,
      size.width - 4,
      size.height,
      topLeft: radius - const Radius.circular(4),
      topRight: radius - const Radius.circular(4),
    );
    canvas
      ..drawRRect(outer, Paint()..color = AppColors.ink)
      ..drawRRect(
        inner,
        Paint()
          ..shader = const LinearGradient(
            colors: [Color(0xFFFFE468), AppColors.gold],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ).createShader(inner.outerRect),
      )
      // Lit from above, like the buttons
      ..drawPath(
        Path.combine(
          PathOperation.difference,
          Path()..addRRect(inner),
          Path()..addRRect(inner.shift(const Offset(0, 4))),
        ),
        Paint()..color = const Color(0x88FFFFFF),
      );
  }

  @override
  bool shouldRepaint(_DoorTabPainter old) => false;
}
