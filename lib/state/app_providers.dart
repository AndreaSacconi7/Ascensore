import 'package:flutter/widgets.dart';
import 'package:provider/provider.dart';

import '../ui/sounds.dart';
import 'app_controller.dart';
import 'settings.dart';

/// Makes the app state available to the widgets: the root, which decides the screen, and its two parts,
/// which pages watch separately so that a change in one does not rebuild what depends only on the other; and what the
/// player has won.
/// The player's [settings] and the [sounds] come along; left out, they start from the defaults, silent.
class AppProviders extends StatelessWidget {
  const AppProviders({super.key, required this.app, this.settings, this.sounds = const Sounds(), required this.child});

  final AppController app;
  final Settings? settings;
  final Sounds sounds;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final settings = this.settings;
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: app),
        ChangeNotifierProvider.value(value: app.session),
        ChangeNotifierProvider.value(value: app.match),
        ChangeNotifierProvider.value(value: app.progress),
        if (settings != null)
          ChangeNotifierProvider.value(value: settings)
        else
          ChangeNotifierProvider(create: (_) => Settings()),
        Provider.value(value: sounds),
      ],
      child: child,
    );
  }
}
