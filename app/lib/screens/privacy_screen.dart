import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../format.dart';
import '../models/privacy.dart';
import '../services/api_client.dart';
import '../widgets/async_loader.dart';

/// Política de privacidade: pública, para ser lida antes de criar a conta.
class PrivacyPolicyScreen extends StatelessWidget {
  const PrivacyPolicyScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Política de Privacidade')),
      body: AsyncLoader<PrivacyPolicy>(
        load: context.read<ApiClient>().getPrivacy,
        builder: (context, policy) => ListView(
          padding: const EdgeInsets.all(20),
          children: [PrivacyText(policy: policy)],
        ),
      ),
    );
  }
}

/// O texto da política, como veio da API.
class PrivacyText extends StatelessWidget {
  const PrivacyText({super.key, required this.policy});

  final PrivacyPolicy policy;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Versão de ${formatDay(policy.updatedAt)}',
          style: theme.textTheme.bodySmall?.copyWith(
            color: theme.colorScheme.onSurfaceVariant,
          ),
        ),
        for (final section in policy.sections) ...[
          const SizedBox(height: 20),
          Text(section.title, style: theme.textTheme.titleMedium),
          for (final paragraph in section.paragraphs) ...[
            const SizedBox(height: 8),
            Text(paragraph, style: theme.textTheme.bodyMedium),
          ],
        ],
        const SizedBox(height: 20),
        Text('Contato', style: theme.textTheme.titleMedium),
        const SizedBox(height: 8),
        Text('Controlador: ${policy.controllerName}'),
        const SizedBox(height: 4),
        SelectableText('Assuntos de privacidade: ${policy.contact}'),
      ],
    );
  }
}
