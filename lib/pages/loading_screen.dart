import 'package:flutter/material.dart';

import '../model/seed.dart';
import '../ui/components.dart';
import '../ui/mascot.dart';

/// Shown while the app gets ready (resuming a saved session): the sign of the game and its first mascot.
/// `web/index.html` draws the same while the app downloads, so the page does not change when it starts.
class LoadingScreen extends StatelessWidget {
  const LoadingScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return const Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          LogoSign(width: 280),
          SizedBox(height: 26),
          SizedBox(width: 170, height: 200, child: Mascot(Seed.COINS)),
          SizedBox(height: 26),
          SizedBox.square(dimension: 34, child: CircularProgressIndicator(strokeWidth: 6)),
        ],
      ),
    );
  }
}
