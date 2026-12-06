import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import 'screens/home_shell.dart';
import 'services/api_client.dart';
import 'services/reminders.dart';
import 'state/session.dart';
import 'theme.dart';
import 'widgets/account_gate.dart';
import 'widgets/achievement_toaster.dart';

void main() {
  runApp(QuizOrtografiaApp(api: ApiClient(), reminders: LocalReminders()));
}

class QuizOrtografiaApp extends StatelessWidget {
  const QuizOrtografiaApp({
    super.key,
    required this.api,
    this.reminders = const NoReminders(),
  });

  final ApiClient api;

  /// Lembrete diário da ofensiva; os testes rodam sem ele.
  final Reminders reminders;

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        Provider<ApiClient>.value(value: api),
        ChangeNotifierProvider<Session>(
          create: (_) => Session(api, reminders)..restore(),
        ),
      ],
      child: MaterialApp(
        title: 'QuizOrtografia',
        debugShowCheckedModeBanner: false,
        theme: buildTheme(Brightness.light),
        darkTheme: buildTheme(Brightness.dark),
        // Fica por cima de todas as telas, inclusive das abertas por rotas.
        builder: (context, child) =>
            AchievementToaster(child: AccountGate(child: child!)),
        home: const HomeShell(),
      ),
    );
  }
}
