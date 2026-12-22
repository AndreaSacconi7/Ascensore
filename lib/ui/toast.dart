import 'dart:async';

import 'package:flutter/material.dart';

import 'components.dart';
import 'theme.dart';

/// Shows short messages over the lower part of [child], clear of a hand of cards.
class ToastHost extends StatefulWidget {
  final Widget child;

  const ToastHost({super.key, required this.child});

  /// Shows [text] on the host around [context].
  static void show(BuildContext context, String text) => context.findAncestorStateOfType<ToastHostState>()?.show(text);

  @override
  State<ToastHost> createState() => ToastHostState();
}

class ToastHostState extends State<ToastHost> {
  String? _text;
  int _count = 0;
  Timer? _timer;

  void show(String text) {
    setState(() {
      _text = text;
      _count++;
    });
    _timer?.cancel();
    // Long enough to read it
    _timer = Timer(Duration(milliseconds: 1500 + 40 * text.length), () => setState(() => _text = null));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        Positioned.fill(child: widget.child),
        if (_text case final text?) Positioned.fill(child: _Toast(key: ValueKey(_count), text)),
      ],
    );
  }
}

class _Toast extends StatelessWidget {
  final String text;

  const _Toast(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Align(
        alignment: const Alignment(0, 0.55),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.9),
          child: Semantics(
            liveRegion: true,
            child: PopIn(
              duration: const Duration(milliseconds: 250),
              child: InkBox(
                color: AppColors.red,
                drop: 4,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                child: Text(text, textAlign: TextAlign.center, style: AppText.show(17, height: 1.15)),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
