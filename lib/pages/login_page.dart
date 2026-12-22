import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../authentication_state.dart';
import '../ui/components.dart';
import '../ui/theme.dart';
import 'offline_sheet.dart';
import '../state/session_controller.dart';
import 'loading_screen.dart';

/// Sign-in and sign-up with email and password. Only shown with email accounts on (see `config.dart`): for now
/// players get an anonymous profile and choose just a nickname.
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isLoginMode = true;
  bool _obscurePassword = true;

  // True after the user submits the form, so a pending check shows in the button, not as a splash
  bool _submitted = false;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  void _submit(SessionController manager) {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (email.isEmpty || password.isEmpty) {
      setState(() => _error = 'Inserisci email e password.');
      return;
    }
    setState(() {
      _error = null;
      _submitted = true;
    });
    if (_isLoginMode) {
      manager.loginWithEmail(email, password);
    } else {
      manager.signUpWithEmail(email, password);
    }
  }

  @override
  Widget build(BuildContext context) {
    final manager = context.watch<SessionController>();
    final loading = manager.authState == AuthenticationState.loading;

    // Take a pending error from the manager and keep it next to the form
    if (manager.authError != null) {
      final error = manager.authError;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        setState(() => _error = error);
        manager.clearAuthError();
      });
    }

    // Resuming a saved session: the loading screen, no form flashing
    if (!_submitted && (loading || manager.authState == AuthenticationState.unknown)) {
      return const LoadingScreen();
    }

    return CenterOrScroll(
      maxWidth: 370,
      child: Column(
        children: [
          const LogoSign(width: 280),
          const SizedBox(height: 22),
          const Text('Da 1 a 10 carte e ritorno: scommetti, gioca, sali.', textAlign: TextAlign.center),
          const SizedBox(height: 16),
          PaperBox(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SegmentedSwitch<bool>(
                  values: const [true, false],
                  selected: _isLoginMode,
                  label: (login) => login ? 'Accedi' : 'Registrati',
                  onChanged: (login) => setState(() {
                    _isLoginMode = login;
                    _error = null;
                  }),
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _emailController,
                  keyboardType: TextInputType.emailAddress,
                  autofillHints: const [AutofillHints.email],
                  textInputAction: TextInputAction.next,
                  decoration: const InputDecoration(hintText: 'Email'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _submit(manager),
                  decoration: InputDecoration(
                    hintText: 'Password',
                    suffixIcon: IconButton(
                      tooltip: _obscurePassword ? 'Mostra password' : 'Nascondi password',
                      icon: Icon(_obscurePassword ? Icons.visibility_rounded : Icons.visibility_off_rounded),
                      onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
                    ),
                  ),
                ),
                if (_error case final error?) ...[
                  const SizedBox(height: 10),
                  Text(error, style: AppText.body(14, color: AppColors.redDeep)),
                ],
                const SizedBox(height: 16),
                AppButton(
                  label: _isLoginMode ? 'Accedi' : 'Crea account',
                  loading: loading && _submitted,
                  onPressed: () => _submit(manager),
                ),
                const SizedBox(height: 4),
              ],
            ),
          ),
          const SizedBox(height: 22),
          AppButton(
            label: 'Gioca offline contro i bot',
            color: ButtonColor.blue,
            onPressed: () => showOfflineSheet(context),
          ),
        ],
      ),
    );
  }
}
