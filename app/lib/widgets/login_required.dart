import 'package:flutter/material.dart';

import '../screens/login_screen.dart';
import 'async_loader.dart';

/// Mostrado no lugar de áreas restritas quando não há usuário logado.
class LoginRequired extends StatelessWidget {
  const LoginRequired({super.key, required this.message});

  final String message;

  @override
  Widget build(BuildContext context) {
    return MessageView(
      icon: Icons.lock_outline,
      message: message,
      actionLabel: 'Entrar',
      onAction: () => ensureLoggedIn(context),
    );
  }
}
