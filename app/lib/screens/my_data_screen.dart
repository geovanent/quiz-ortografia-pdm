import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';

import '../services/api_client.dart';
import '../widgets/async_loader.dart';

/// Cópia de tudo o que o jogo guarda sobre o jogador, para ler ou levar.
class MyDataScreen extends StatelessWidget {
  const MyDataScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Meus dados')),
      body: AsyncLoader<String>(
        load: context.read<ApiClient>().exportData,
        builder: (context, data) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(
              'Isto é tudo o que o QuizOrtografia guarda sobre você. A senha '
              'não aparece porque não é guardada em forma legível.',
              style: theme.textTheme.bodyMedium,
            ),
            const SizedBox(height: 12),
            FilledButton.tonalIcon(
              onPressed: () async {
                final messenger = ScaffoldMessenger.of(context);
                await Clipboard.setData(ClipboardData(text: data));
                messenger.showSnackBar(
                  const SnackBar(content: Text('Dados copiados.')),
                );
              },
              icon: const Icon(Icons.copy_rounded),
              label: const Text('Copiar tudo'),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(12),
              ),
              child: SelectableText(
                data,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
