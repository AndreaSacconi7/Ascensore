import 'package:flutter/material.dart';

import '../../ui/components.dart';
import '../../ui/drawings.dart';
import '../../ui/theme.dart';

/// A page of the menu: its title, with something on either side, and [children] that scroll under it.
class MenuLayout extends StatelessWidget {
  final Widget? leading;
  final String title;
  final Widget trailing;

  /// Between the title and what scrolls.
  final Widget? header;
  final List<Widget> children;

  const MenuLayout({
    super.key,
    this.leading,
    required this.title,
    required this.trailing,
    this.header,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    final header = this.header;
    return SafeArea(
      bottom: false,
      child: Column(
        children: [
          ContentWidth(
            heightFactor: 1,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 10,
                children: [
                  Row(
                    spacing: 10,
                    children: [
                      if (leading != null) leading!,
                      Expanded(
                        child: FittedBox(
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Text(title, style: AppText.show(30)),
                        ),
                      ),
                      trailing,
                    ],
                  ),
                  if (header != null) header,
                ],
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              // Room at the end for the open tab, which rises over the page
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 40),
              child: ContentWidth(
                heightFactor: 1,
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class MenuHeading extends StatelessWidget {
  final String text;

  const MenuHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(text, style: AppText.show(20)));
}

class MenuNote extends StatelessWidget {
  final String text;

  const MenuNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Text(text, style: AppText.body(14, color: AppColors.soft));
}

class CoinsPill extends StatelessWidget {
  final int coins;
  final double height;

  const CoinsPill(this.coins, {super.key, this.height = 46});

  @override
  Widget build(BuildContext context) =>
      Pill(icon: GameIcon.coin, text: '$coins', semanticLabel: '$coins denari', height: height);
}

/// Lays out what [builder] makes in rows of three, telling it how wide each one is.
class ThreeColumns extends StatelessWidget {
  final List<Widget> Function(BuildContext context, double width) builder;

  const ThreeColumns({super.key, required this.builder});

  static const _gap = 11.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // Rounded down, or a hair too much would send the third to a new row
        final width = ((constraints.maxWidth - 2 * _gap) / 3).floorToDouble();
        return Wrap(
          spacing: _gap,
          runSpacing: 18,
          children: [for (final child in builder(context, width)) SizedBox(width: width, child: child)],
        );
      },
    );
  }
}
