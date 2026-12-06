import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../state/session.dart';
import '../widgets/spend_dialog.dart';
import 'login_screen.dart';
import 'quiz_screen.dart';

/// Caminho único para entrar em uma lição. Passa, nesta ordem, por tudo o que
/// pode impedir o jogo: login, lição ainda não comprada e espera depois de
/// uma derrota. Só abre a lição se o jogador resolver cada etapa.
Future<void> startLesson(
  BuildContext context,
  String topicId, {
  bool replace = false,
}) async {
  if (!await ensureLoggedIn(context) || !context.mounted) return;
  final session = context.read<Session>();

  var stage = session.progress?.stageFor(topicId);
  if (stage != null && stage.locked) {
    final unlocked = await confirmSpend(
      context,
      title: 'Liberar esta fase?',
      message:
          'Use seus cristais para liberar a lição. Depois de liberada, ela '
          'fica sua para sempre.',
      price: stage.unlockPrice,
      confirmLabel: 'Liberar',
      onConfirm: () => session.unlockLesson(topicId),
    );
    if (!unlocked || !context.mounted) return;
    stage = session.progress?.stageFor(topicId);
  }

  if (stage != null && stage.coolingDown) {
    final skipped = await confirmSpend(
      context,
      title: 'Lição em espera',
      message:
          'Você foi derrotado nesta lição. Ela volta em '
          '${formatWait(stage.cooldownUntil!)}, ou você pode pagar para '
          'jogar agora.',
      price: session.progress!.skipCooldownPrice,
      confirmLabel: 'Jogar agora',
      cancelLabel: 'Esperar',
      onConfirm: () => session.skipCooldown(topicId),
    );
    if (!skipped || !context.mounted) return;
  }

  final route = MaterialPageRoute<void>(
    builder: (_) => QuizScreen(topicId: topicId),
  );
  final navigator = Navigator.of(context);
  if (replace) {
    await navigator.pushReplacement(route);
  } else {
    await navigator.push(route);
  }
}
