import 'package:flutter/material.dart';

import 'drawings.dart';
import 'suits.dart';
import 'theme.dart';

/// The lift shaft every screen is in: bright blue, papered with the four suits.
class AppBackground extends StatelessWidget {
  final Widget child;

  const AppBackground({super.key, required this.child});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(gradient: AppColors.backgroundGradient),
      child: Stack(children: [const Positioned.fill(child: SuitWallpaper()), Positioned.fill(child: child)]),
    );
  }
}

/// The building block of the whole look: a box with a thick ink outline that can have a lit top edge ([light]), a
/// darker base ([base]) and a hard shadow below ([drop], painted outside the box like any shadow).
class InkBox extends StatelessWidget {
  final Widget? child;
  final Color color;
  final Gradient? gradient;
  final double border;
  final double radius;
  final double light;
  final Color lightColor;
  final double base;
  final Color baseColor;
  final double drop;

  /// A thin inner frame, like polished brass.
  final double ring;
  final EdgeInsetsGeometry padding;

  /// Cuts [child] to the inside of the outline.
  final bool clip;

  const InkBox({
    super.key,
    this.child,
    this.color = AppColors.deep,
    this.gradient,
    this.border = 3,
    this.radius = 14,
    this.light = 0,
    this.lightColor = const Color(0x70FFFFFF),
    this.base = 0,
    this.baseColor = AppColors.amber,
    this.drop = 0,
    this.ring = 0,
    this.padding = EdgeInsets.zero,
    this.clip = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget? content = child == null ? null : Padding(padding: padding, child: child);
    if (clip) content = ClipRRect(borderRadius: BorderRadius.circular(radius - border), child: content);
    return CustomPaint(
      painter: _InkBoxPainter(this),
      child: Padding(padding: EdgeInsets.all(border), child: content),
    );
  }
}

class _InkBoxPainter extends CustomPainter {
  final InkBox box;

  const _InkBoxPainter(this.box);

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final outer = RRect.fromRectAndRadius(rect, Radius.circular(box.radius));
    final ink = Paint()..color = AppColors.ink;
    if (box.drop > 0) canvas.drawRRect(outer.shift(Offset(0, box.drop)), ink);
    canvas.drawRRect(outer, ink);

    final inner = outer.deflate(box.border);
    final fill = Paint()..color = box.color;
    if (box.gradient != null) fill.shader = box.gradient!.createShader(inner.outerRect);
    canvas.drawRRect(inner, fill);

    // What is left of the inside once it is shifted: a band that follows the rounded corners
    void band(double dy, Color color) => canvas.drawPath(
          Path.combine(PathOperation.difference, Path()..addRRect(inner), Path()..addRRect(inner.shift(Offset(0, dy)))),
          Paint()..color = color,
        );
    if (box.base > 0) band(-box.base, box.baseColor);
    if (box.light > 0) band(box.light, box.lightColor);
    if (box.ring > 0) canvas.drawDRRect(inner, inner.deflate(box.ring), Paint()..color = AppColors.goldLight);
  }

  @override
  bool shouldRepaint(_InkBoxPainter old) {
    final a = box, b = old.box;
    return a.color != b.color ||
        a.gradient != b.gradient ||
        a.border != b.border ||
        a.radius != b.radius ||
        a.light != b.light ||
        a.lightColor != b.lightColor ||
        a.base != b.base ||
        a.baseColor != b.baseColor ||
        a.drop != b.drop ||
        a.ring != b.ring;
  }
}

/// White lettering with an ink outline, for buttons and big titles.
class OutlinedText extends StatelessWidget {
  final String text;
  final double size;
  final double stroke;
  final String? family;

  const OutlinedText(this.text, {super.key, this.size = 18, this.stroke = 5, this.family});

  /// An icon drawn the same way.
  OutlinedText.icon(IconData icon, {super.key, this.size = 24, this.stroke = 5})
      : text = String.fromCharCode(icon.codePoint),
        family = icon.fontFamily;

  @override
  Widget build(BuildContext context) {
    var style = AppText.show(size, height: family == null ? 1.15 : 1).copyWith(fontFamily: family);
    if (family == null) style = style.copyWith(letterSpacing: 0.4);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeJoin = StrokeJoin.round
      ..color = AppColors.ink;
    Text line(TextStyle style) => Text(text, style: style, textAlign: TextAlign.center, softWrap: false);
    final lettering = Stack(
      children: [
        ExcludeSemantics(child: line(style.copyWith(foreground: outline))),
        line(style),
      ],
    );
    return family == null ? lettering : ExcludeSemantics(child: lettering);
  }
}

enum ButtonColor {
  gold(AppColors.gold, AppColors.amber),
  green(AppColors.green, AppColors.greenDeep),
  red(AppColors.red, AppColors.redDeep),
  blue(AppColors.royal, AppColors.royalDeep),
  sky(AppColors.sky, AppColors.skyDeep),

  /// The two game modes, without and with special cards.
  classic(Color(0xFF2FAE74), Color(0xFF1B7D50)),
  special(Color(0xFFA955F2), Color(0xFF7430B8));

  final Color face;
  final Color base;

  const ButtonColor(this.face, this.base);
}

/// A thick button that sinks onto its shadow when pressed. Grey with nothing to do.
class ChunkyButton extends StatefulWidget {
  final Widget child;
  final VoidCallback? onPressed;
  final ButtonColor color;
  final double? width;
  final double height;
  final double border;
  final double radius;
  final EdgeInsetsGeometry padding;

  /// Keeps the colour while [onPressed] is null, because it is busy rather than unavailable.
  final bool busy;

  /// For a button that is one choice of several.
  final bool? selected;
  final String? semanticLabel;

  const ChunkyButton({
    super.key,
    required this.child,
    required this.onPressed,
    this.color = ButtonColor.sky,
    this.width,
    this.height = 48,
    this.border = 3,
    this.radius = 14,
    this.padding = EdgeInsets.zero,
    this.busy = false,
    this.selected,
    this.semanticLabel,
  });

  @override
  State<ChunkyButton> createState() => _ChunkyButtonState();
}

class _ChunkyButtonState extends State<ChunkyButton> {
  static const _travel = 4.0;

  bool _pressed = false;
  bool _focused = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onPressed != null;
    final live = enabled || widget.busy;
    return Semantics(
      button: true,
      enabled: enabled,
      selected: widget.selected,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.semanticLabel != null ? widget.onPressed : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 80),
        transform: Matrix4.translationValues(0, _pressed ? _travel : 0, 0),
        width: widget.width,
        height: widget.height,
        foregroundDecoration: _focused
            ? BoxDecoration(
                borderRadius: BorderRadius.circular(widget.radius),
                border: Border.all(color: Colors.white, width: 3),
              )
            : null,
        child: InkBox(
          color: live ? widget.color.face : AppColors.grey,
          border: widget.border,
          radius: widget.radius,
          light: 3,
          base: _pressed ? 4 : 6,
          baseColor: live ? widget.color.base : AppColors.greyDeep,
          drop: _pressed ? 0 : _travel,
          child: Material(
            type: MaterialType.transparency,
            child: InkWell(
              splashFactory: NoSplash.splashFactory,
              highlightColor: Colors.transparent,
              hoverColor: Colors.white.withValues(alpha: 0.12),
              focusColor: Colors.transparent,
              borderRadius: BorderRadius.circular(widget.radius - widget.border),
              onTap: widget.onPressed,
              onHighlightChanged: (pressed) => setState(() => _pressed = pressed),
              onFocusChange: (focused) => setState(() => _focused = focused),
              // The base takes the bottom of the box: the label sits on the face above it
              child: Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Padding(padding: widget.padding, child: Center(child: widget.child)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The usual button: a label, or a spinner while [loading].
class AppButton extends StatelessWidget {
  final String label;
  final VoidCallback? onPressed;
  final ButtonColor color;
  final bool loading;
  final GameIcon? icon;
  final String? semanticLabel;

  /// The one big button of the home.
  final bool big;

  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.color = ButtonColor.gold,
    this.loading = false,
    this.icon,
    this.semanticLabel,
    this.big = false,
  });

  @override
  Widget build(BuildContext context) {
    return ChunkyButton(
      color: color,
      onPressed: loading ? null : onPressed,
      busy: loading,
      height: big ? 76 : 50,
      border: big ? 4 : 3,
      radius: big ? 18 : 14,
      semanticLabel: semanticLabel,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      child: loading
          ? SizedBox.square(
              dimension: big ? 30 : 22,
              child: const CircularProgressIndicator(strokeWidth: 4, color: AppColors.ink),
            )
          : FittedBox(
              fit: BoxFit.scaleDown,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 7,
                children: [
                  if (icon != null) Drawing.icon(icon!, size: 20),
                  OutlinedText(label, size: big ? 36 : 18, stroke: big ? 6 : 5),
                ],
              ),
            ),
    );
  }
}

/// Small square button with a symbol, for the corners of a screen.
class SquareButton extends StatelessWidget {
  final IconData? icon;

  /// Points the icon the other way.
  final bool mirrored;
  final String? text;
  final String tooltip;
  final VoidCallback? onPressed;
  final ButtonColor color;
  final double size;

  /// For glyphs that fill little of their box.
  final double iconScale;

  const SquareButton({
    super.key,
    this.icon,
    this.mirrored = false,
    this.text,
    required this.tooltip,
    required this.onPressed,
    this.color = ButtonColor.blue,
    this.size = 48,
    this.iconScale = 0.54,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      excludeFromSemantics: true,
      child: ChunkyButton(
        color: color,
        onPressed: onPressed,
        width: size,
        height: size,
        semanticLabel: tooltip,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: icon != null
              ? Transform.flip(flipX: mirrored, child: OutlinedText.icon(icon!, size: size * iconScale))
              : OutlinedText(text!, size: size * 0.46),
        ),
      ),
    );
  }
}

/// Two or more choices in an ink track, the selected one raised and lit.
class SegmentedSwitch<T> extends StatelessWidget {
  final List<T> values;
  final T selected;
  final String Function(T value) label;
  final GameIcon? Function(T value)? icon;
  final ValueChanged<T> onChanged;

  const SegmentedSwitch({
    super.key,
    required this.values,
    required this.selected,
    required this.label,
    this.icon,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 52,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(16)),
      child: Row(
        spacing: 4,
        children: [for (final value in values) Expanded(child: _segment(value, value == selected))],
      ),
    );
  }

  Widget _segment(T value, bool isSelected) {
    final icon = this.icon?.call(value);
    final text = Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Row(
          spacing: 5,
          children: [
            Text(label(value), style: AppText.show(18, color: isSelected ? AppColors.ink : AppColors.faint)),
            if (icon != null) Drawing.icon(icon, size: 20),
          ],
        ),
      ),
    );
    return Semantics(
      button: true,
      selected: isSelected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(value),
        child: isSelected
            ? InkBox(
                color: AppColors.sky,
                border: 0,
                radius: 12,
                light: 3,
                lightColor: const Color(0x88FFFFFF),
                base: 4,
                baseColor: AppColors.skyDeep,
                child: text,
              )
            : text,
      ),
    );
  }
}

/// A row of numbers to pick one from: how many players.
class CountPicker extends StatelessWidget {
  final List<int> values;
  final int selected;
  final String unit;
  final ValueChanged<int> onChanged;
  final double buttonWidth;

  const CountPicker({
    super.key,
    required this.values,
    required this.selected,
    required this.unit,
    required this.onChanged,
    this.buttonWidth = 46,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        for (final value in values)
          ChunkyButton(
            color: value == selected ? ButtonColor.green : ButtonColor.blue,
            width: buttonWidth,
            height: 52,
            selected: value == selected,
            semanticLabel: '$value $unit',
            onPressed: () => onChanged(value),
            child: FittedBox(fit: BoxFit.scaleDown, child: OutlinedText('$value', size: 23)),
          ),
      ],
    );
  }
}

/// The name of the game on a brass sign screwed slightly askew.
class LogoSign extends StatelessWidget {
  final double width;

  const LogoSign({super.key, required this.width});

  static const _artwork = 1000 / 192;

  /// Height of a sign of this [width], to lay things out around it.
  static double heightFor(double width) => (width - 48) / _artwork + 34;

  @override
  Widget build(BuildContext context) {
    Widget screw() => Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: const Color(0xFFB86F00),
            border: Border.all(color: AppColors.ink, width: 2),
          ),
        );
    return Transform.rotate(
      angle: -0.035,
      child: SizedBox(
        width: width,
        height: heightFor(width),
        child: InkBox(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFE468), AppColors.gold, Color(0xFFFFB81F)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
          border: 4,
          radius: 18,
          light: 4,
          lightColor: const Color(0x88FFFFFF),
          base: 6,
          drop: 6,
          child: Row(
            children: [
              const SizedBox(width: 6),
              screw(),
              const SizedBox(width: 4),
              Expanded(child: Image.asset('assets/brand/logo.png', semanticLabel: 'Ascensore')),
              const SizedBox(width: 4),
              screw(),
              const SizedBox(width: 6),
            ],
          ),
        ),
      ),
    );
  }
}

/// Anything that can be tapped and is not a button of its own.
class Tappable extends StatelessWidget {
  final String label;
  final bool? selected;
  final VoidCallback? onTap;
  final Widget child;

  const Tappable({super.key, required this.label, this.selected, required this.onTap, required this.child});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      enabled: onTap != null,
      selected: selected,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: child),
      ),
    );
  }
}

/// A small count on a dark plate: trophies, coins, cards.
class Pill extends StatelessWidget {
  final GameIcon? icon;
  final String text;
  final String semanticLabel;
  final double height;
  final VoidCallback? onTap;

  /// Something new to see behind it.
  final bool news;

  const Pill({
    super.key,
    this.icon,
    required this.text,
    required this.semanticLabel,
    this.height = 46,
    this.onTap,
    this.news = false,
  });

  @override
  Widget build(BuildContext context) {
    final pill = Stack(
      clipBehavior: Clip.none,
      children: [
        SizedBox(
          height: height,
          child: InkBox(
            light: 3,
            lightColor: const Color(0x26FFFFFF),
            drop: 4,
            padding: EdgeInsets.only(left: icon == null ? 10 : 6, right: 10),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 5,
              children: [
                if (icon != null) Drawing.icon(icon!, size: 24),
                Text(text, style: AppText.show(18)),
              ],
            ),
          ),
        ),
        if (news) const Positioned(right: -7, top: -7, child: NewsDot()),
      ],
    );
    return onTap == null
        ? Semantics(label: semanticLabel, excludeSemantics: true, child: pill)
        : Tappable(label: '$semanticLabel${news ? ', novità' : ''}', onTap: onTap, child: pill);
  }
}

/// Something new is waiting here.
class NewsDot extends StatelessWidget {
  const NewsDot({super.key});

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Novità',
      child: Container(
        width: 17,
        height: 17,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: AppColors.red,
          border: Border.all(color: AppColors.ink, width: 3),
        ),
      ),
    );
  }
}

/// Something won: a drawing and how much of it, on ink.
class RewardChip extends StatelessWidget {
  final Widget drawing;
  final String text;

  const RewardChip({super.key, required this.drawing, required this.text});

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 42,
      padding: const EdgeInsets.only(left: 8, right: 12),
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(13)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 6,
        children: [
          SizedBox.square(dimension: 27, child: drawing),
          Flexible(child: FittedBox(fit: BoxFit.scaleDown, child: Text(text, style: AppText.show(18)))),
        ],
      ),
    );
  }
}

/// A word on a small dark or coloured plate: "Nel mazzo", "Preso".
class InkTag extends StatelessWidget {
  final String text;
  final Color color;
  final double size;

  const InkTag(this.text, {super.key, this.color = AppColors.ink, this.size = 15});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.ink, width: 2),
      ),
      child: Text(
        text,
        softWrap: false,
        style: AppText.show(size, color: color == AppColors.ink ? Colors.white : AppColors.ink, height: 1),
      ),
    );
  }
}

/// The red roof of a building.
class Roof extends StatelessWidget {
  const Roof({super.key});

  @override
  Widget build(BuildContext context) =>
      const SizedBox(height: 26, child: CustomPaint(painter: _RoofPainter(), size: Size.infinite));
}

class _RoofPainter extends CustomPainter {
  const _RoofPainter();

  @override
  void paint(Canvas canvas, Size size) {
    Path slope(double inset) => Path()
      ..addPolygon([
        Offset(size.width * 0.05 + inset, inset),
        Offset(size.width * 0.95 - inset, inset),
        Offset(size.width - inset * 1.6, size.height - inset),
        Offset(inset * 1.6, size.height - inset),
      ], true);
    canvas
      ..drawPath(slope(0), Paint()..color = AppColors.ink)
      ..drawPath(slope(4), Paint()..color = AppColors.red);
  }

  @override
  bool shouldRepaint(_RoofPainter old) => false;
}

/// How much is done, or how much time is left.
class ProgressBar extends StatelessWidget {
  final double value;

  const ProgressBar(this.value, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      height: 13,
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.ink, borderRadius: BorderRadius.circular(8)),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(5),
        child: ColoredBox(
          color: Colors.white,
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0.0, 1.0),
            child: const ColoredBox(color: AppColors.green, child: SizedBox.expand()),
          ),
        ),
      ),
    );
  }
}

/// Breathing on the spot, feet on the ground.
class Bobbing extends StatefulWidget {
  final Widget child;
  final Duration duration;

  const Bobbing({super.key, required this.child, this.duration = const Duration(milliseconds: 1200)});

  @override
  State<Bobbing> createState() => _BobbingState();
}

class _BobbingState extends State<Bobbing> with SingleTickerProviderStateMixin {
  late final AnimationController _breath = AnimationController(vsync: this, duration: widget.duration);
  late final Animation<double> _curve = CurvedAnimation(parent: _breath, curve: Curves.easeInOut);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (MediaQuery.disableAnimationsOf(context)) {
      _breath.reset();
    } else if (!_breath.isAnimating) {
      _breath.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _breath.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _curve,
      builder: (context, child) => Transform.scale(
        scaleX: 1 + 0.025 * _curve.value,
        scaleY: 1 - 0.03 * _curve.value,
        alignment: Alignment.bottomCenter,
        child: child,
      ),
      child: RepaintBoundary(child: widget.child),
    );
  }
}

/// Appears with a bounce.
class PopIn extends StatelessWidget {
  final Widget child;
  final Duration duration;

  const PopIn({super.key, required this.child, this.duration = const Duration(milliseconds: 300)});

  static final _scale = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.6, end: 1.08), weight: 60),
    TweenSequenceItem(tween: Tween(begin: 1.08, end: 1.0), weight: 40),
  ]);

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: duration,
      builder: (context, t, child) => Transform.scale(scale: _scale.transform(t), child: child),
      child: child,
    );
  }
}

/// The light box forms and dialogs are written on, in ink.
class PaperBox extends StatelessWidget {
  final Widget child;

  /// Off for a [child] that scrolls by itself.
  final bool scrolls;

  const PaperBox({super.key, required this.child, this.scrolls = true});

  @override
  Widget build(BuildContext context) {
    return InkBox(
      color: AppColors.paper,
      border: 4,
      radius: 24,
      drop: 6,
      clip: true,
      child: Material(
        type: MaterialType.transparency,
        child: DefaultTextStyle.merge(
          style: AppText.body(16, color: AppColors.ink).copyWith(fontWeight: FontWeight.w700),
          child: scrolls
              ? SingleChildScrollView(padding: const EdgeInsets.all(16), child: child)
              : Padding(padding: const EdgeInsets.all(16), child: child),
        ),
      ),
    );
  }
}

/// Title of a [PaperBox], with the button to close it.
class PaperTitle extends StatelessWidget {
  final String text;

  const PaperTitle(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        spacing: 8,
        children: [
          Expanded(child: Text(text, style: AppText.show(28, color: AppColors.ink, height: 1.05))),
          SquareButton(
            icon: Icons.close_rounded,
            color: ButtonColor.red,
            tooltip: 'Chiudi',
            onPressed: () => Navigator.of(context).pop(),
          ),
        ],
      ),
    );
  }
}

/// A smaller heading inside a [PaperBox].
class PaperHeading extends StatelessWidget {
  final String text;

  const PaperHeading(this.text, {super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 12, bottom: 7),
        child: Text(text, style: AppText.show(19, color: AppColors.ink)),
      );
}

/// Something worth noticing in a [PaperBox].
class PaperNote extends StatelessWidget {
  final String text;

  const PaperNote(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.paperLine, width: 3),
      ),
      child: Text(text),
    );
  }
}

/// Opens a [PaperBox] in the middle of the screen; a tap outside closes it.
Future<T?> showPaper<T>(
  BuildContext context, {
  required String label,
  bool scrolls = true,
  required WidgetBuilder builder,
}) {
  return showDialog<T>(
    context: context,
    barrierColor: AppColors.ink.withValues(alpha: 0.75),
    barrierLabel: 'Chiudi',
    builder: (context) => SafeArea(
      minimum: const EdgeInsets.all(14),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 370),
          child: Semantics(
            scopesRoute: true,
            namesRoute: true,
            explicitChildNodes: true,
            label: label,
            child: PopIn(
                duration: const Duration(milliseconds: 220),
                child: PaperBox(scrolls: scrolls, child: Builder(builder: builder))),
          ),
        ),
      ),
    ),
  );
}

/// Keeps content readable on wide screens.
class ContentWidth extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  /// 1 to be as tall as [child] instead of filling the height.
  final double? heightFactor;

  const ContentWidth({super.key, required this.child, this.maxWidth = 440, this.heightFactor});

  @override
  Widget build(BuildContext context) {
    return Center(
      heightFactor: heightFactor,
      child: ConstrainedBox(constraints: BoxConstraints(maxWidth: maxWidth), child: child),
    );
  }
}

/// Centres [child] on the screen, and lets it scroll when it needs more room than there is.
class CenterOrScroll extends StatelessWidget {
  final Widget child;
  final double maxWidth;

  const CenterOrScroll({super.key, required this.child, this.maxWidth = 410});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
          child: ContentWidth(maxWidth: maxWidth, child: child),
        ),
      ),
    );
  }
}
