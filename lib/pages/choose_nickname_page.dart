import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../message/player_info_response.dart';
import '../model/seed.dart';
import '../state/app_controller.dart';
import '../state/session_controller.dart';
import '../state/settings.dart';
import '../ui/components.dart';
import '../ui/mascot.dart';
import '../ui/theme.dart';

/// Shown once per account: the public name other players see (never the email address).
class ChooseNicknamePage extends StatefulWidget {
  const ChooseNicknamePage({super.key});

  /// Same rule as the server: 3 to 16 letters, digits or underscores.
  static final nicknamePattern = RegExp(r'^[A-Za-z0-9_]{3,16}$');

  @override
  State<ChooseNicknamePage> createState() => _ChooseNicknamePageState();
}

class _ChooseNicknamePageState extends State<ChooseNicknamePage> {
  final _controller = TextEditingController();
  String? _localError;

  @override
  void initState() {
    super.initState();
    _controller.addListener(() => setState(() => _localError = null));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _submit(SessionController manager) {
    final nickname = _controller.text.trim();
    if (!ChooseNicknamePage.nicknamePattern.hasMatch(nickname)) {
      setState(() => _localError = 'Da 3 a 16 caratteri: lettere, numeri o _');
      return;
    }
    manager.submitNickname(nickname);
  }

  String? _serverErrorText(String? code) => switch (code) {
        PlayerInfoResponse.nicknameTaken => 'Questo nickname è già in uso, scegline un altro.',
        PlayerInfoResponse.nicknameInvalid => 'Da 3 a 16 caratteri: lettere, numeri o _',
        _ => null,
      };

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<SessionController>();
    final error = _localError ?? _serverErrorText(manager.nicknameError);
    final mascot = context.select<Settings, Seed>((s) => s.mascot);

    return CenterOrScroll(
      maxWidth: 370,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 170, child: Mascot(mascot, mood: Mood.happy)),
          const SizedBox(height: 14),
          PaperBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text('Il tuo nickname', style: AppText.show(28, color: AppColors.ink)),
                const SizedBox(height: 6),
                const Text('È l\'unica cosa che gli altri giocatori vedono di te.'),
                const SizedBox(height: 12),
                TextField(
                  controller: _controller,
                  maxLength: 16,
                  autofocus: true,
                  onSubmitted: (_) => _submit(manager),
                  decoration: InputDecoration(hintText: 'Nickname', errorText: error, errorMaxLines: 2),
                ),
                const SizedBox(height: 10),
                Row(
                  spacing: 12,
                  children: [
                    // An anonymous profile is not signed out of (it would be lost): the player just goes back
                    Expanded(
                      child: manager.emailAccounts
                          ? AppButton(label: 'Esci', color: ButtonColor.blue, onPressed: manager.logOut)
                          : AppButton(
                              label: 'Annulla',
                              color: ButtonColor.blue,
                              onPressed: context.read<AppController>().cancelNickname,
                            ),
                    ),
                    Expanded(
                      child: AppButton(
                        label: 'Continua',
                        color: ButtonColor.green,
                        loading: manager.submittingNickname,
                        onPressed: () => _submit(manager),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
