import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:ascensore_client/pages/choose_nickname_page.dart';
import 'package:ascensore_client/pages/game_over_screen.dart';
import 'package:ascensore_client/pages/game_screen.dart';
import 'package:ascensore_client/pages/loading_screen.dart';
import 'package:ascensore_client/pages/login_page.dart';
import 'package:ascensore_client/pages/main_menu_screen.dart';
import 'package:ascensore_client/pages/session_replaced_page.dart';

import 'app_screen_state.dart';
import 'network/server_link.dart';
import 'state/app_controller.dart';
import 'state/match_controller.dart';
import 'state/session_controller.dart';
import 'ui/components.dart';
import 'ui/theme.dart';
import 'ui/toast.dart';

/// Shared background, the page for the current screen, server notices as toasts,
/// and a banner while the connection is being restored.
class AppWrapper extends StatefulWidget {
  const AppWrapper({super.key});

  @override
  State<AppWrapper> createState() => _AppWrapperState();
}

class _AppWrapperState extends State<AppWrapper> {
  MatchController? _match;
  final _toasts = GlobalKey<ToastHostState>();

  @override
  void initState() {
    super.initState();
    // Resumes the saved profile, if any, so the player is known by the time they reach the menu
    WidgetsBinding.instance.addPostFrameCallback((_) => context.read<SessionController>().checkLoginStatus());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final match = context.read<MatchController>();
    if (match != _match) {
      _match?.removeListener(_showNotice);
      _match = match..addListener(_showNotice);
    }
  }

  @override
  void dispose() {
    _match?.removeListener(_showNotice);
    super.dispose();
  }

  void _showNotice() {
    final notice = _match?.consumeNotice();
    if (notice != null) _toasts.currentState?.show(notice);
  }

  @override
  Widget build(BuildContext context) {
    final screen = context.select<AppController, AppScreenState>((app) => app.screen);
    // Offline matches do not need the connection, so its state is not shown during them
    final offline = context.select<MatchController, bool>((m) => m.isOffline);
    final linkState = context.select<SessionController, LinkState>((s) => s.linkState);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: AppBackground(
        child: ToastHost(
          key: _toasts,
          child: Stack(
            children: [
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 250),
                child: KeyedSubtree(key: ValueKey(screen), child: _buildScreen(screen)),
              ),
              if (linkState == LinkState.reconnecting && !offline) const _ReconnectingBanner(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScreen(AppScreenState state) {
    switch (state) {
      case AppScreenState.loading:
        return const LoadingScreen();
      case AppScreenState.login:
        return const LoginPage();
      case AppScreenState.chooseNickname:
        return const ChooseNicknamePage();
      case AppScreenState.mainMenu:
        return const MainMenuScreen();
      case AppScreenState.inGame:
        return const GameScreen();
      case AppScreenState.sessionReplaced:
        return const SessionReplacedPage();
      case AppScreenState.gameOver:
        return const GameOverScreen();
    }
  }
}

class _ReconnectingBanner extends StatelessWidget {
  const _ReconnectingBanner();

  @override
  Widget build(BuildContext context) {
    // Over the buttons at the top, which still work
    return IgnorePointer(
      child: Align(
        alignment: Alignment.topCenter,
        child: SafeArea(
          minimum: const EdgeInsets.all(8),
          child: InkBox(
            color: AppColors.gold,
            drop: 4,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 10,
              children: [
                const SizedBox.square(
                  dimension: 16,
                  child: CircularProgressIndicator(strokeWidth: 3, color: AppColors.ink),
                ),
                Flexible(
                  child: Text('Bloccati tra due piani: mi ricollego…', style: AppText.show(16, color: AppColors.ink)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
