import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/privacy.dart';
import '../screens/privacy_screen.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import 'async_loader.dart';

/// Fica na frente do jogo em dois casos: conta com exclusão agendada, que só
/// pode cancelar ou sair, e conta que ainda não aceitou a política atual.
class AccountGate extends StatelessWidget {
  const AccountGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final user = context.watch<Session>().user;
    final Widget? gate = user?.deletionAt != null
        ? _PendingDeletion(deletionAt: user!.deletionAt!)
        : (user != null && !user.privacyAccepted ? const _Consent() : null);
    // O jogo continua montado por baixo: ao sair do bloqueio, o jogador
    // volta para onde estava.
    return Stack(
      children: [
        Offstage(offstage: gate != null, child: child),
        ?gate,
      ],
    );
  }
}

/// Botões de uma tela de bloqueio: rodam a ação e mostram o erro, se houver.
mixin _GateActions<T extends StatefulWidget> on State<T> {
  bool busy = false;
  String? error;

  Future<void> run(Future<void> Function() action) async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      await action();
    } on ApiException catch (cause) {
      error = cause.message;
    }
    if (mounted) setState(() => busy = false);
  }

  Widget errorText(BuildContext context) => error == null
      ? const SizedBox.shrink()
      : Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            error!,
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        );
}

class _PendingDeletion extends StatefulWidget {
  const _PendingDeletion({required this.deletionAt});

  final DateTime deletionAt;

  @override
  State<_PendingDeletion> createState() => _PendingDeletionState();
}

class _PendingDeletionState extends State<_PendingDeletion> with _GateActions {
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.read<Session>();
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(28),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Icon(
                    Icons.delete_forever_rounded,
                    size: 64,
                    color: theme.colorScheme.error,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Conta em exclusão',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Você pediu para apagar sua conta. Ela e todos os seus '
                    'dados serão apagados de vez em '
                    '${formatDay(widget.deletionAt)}.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyLarge,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Até lá você não aparece no ranking. Se foi um engano, é '
                    'só cancelar: nada foi perdido.',
                    textAlign: TextAlign.center,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 24),
                  errorText(context),
                  FilledButton.icon(
                    onPressed: busy ? null : () => run(session.cancelDeletion),
                    icon: const Icon(Icons.undo_rounded),
                    label: const Text('Cancelar exclusão'),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: busy ? null : session.logout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Sair'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Consent extends StatefulWidget {
  const _Consent();

  @override
  State<_Consent> createState() => _ConsentState();
}

class _ConsentState extends State<_Consent> with _GateActions {
  bool _loaded = false;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final session = context.read<Session>();
    return Scaffold(
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Política de Privacidade'),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
              child: Text(
                'Para continuar jogando, leia e aceite como cuidamos dos seus '
                'dados.',
                style: theme.textTheme.bodyLarge,
              ),
            ),
            Expanded(
              child: AsyncLoader<PrivacyPolicy>(
                load: () async {
                  final policy = await context.read<ApiClient>().getPrivacy();
                  if (mounted) setState(() => _loaded = true);
                  return policy;
                },
                builder: (context, policy) => ListView(
                  padding: const EdgeInsets.all(20),
                  children: [PrivacyText(policy: policy)],
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  errorText(context),
                  FilledButton(
                    onPressed: busy || !_loaded
                        ? null
                        : () => run(session.acceptPrivacy),
                    child: const Text('Li e aceito'),
                  ),
                  const SizedBox(height: 8),
                  TextButton(
                    onPressed: busy ? null : session.logout,
                    child: const Text('Sair'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
