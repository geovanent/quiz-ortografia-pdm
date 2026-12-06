import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/topic.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../widgets/async_loader.dart';
import '../widgets/cooldown_ticker.dart';
import 'lesson_gate.dart';
import 'login_screen.dart';

/// Explicação e exemplos de um tópico. É pública, mesmo para lições que
/// custam cristais; favoritar e jogar pedem login.
class TopicDetailScreen extends StatefulWidget {
  const TopicDetailScreen({super.key, required this.topicId, this.title});

  final String topicId;

  /// Título já conhecido por quem abre a tela; sem ele, aparece quando o
  /// tópico termina de carregar.
  final String? title;

  @override
  State<TopicDetailScreen> createState() => _TopicDetailScreenState();
}

class _TopicDetailScreenState extends State<TopicDetailScreen> {
  late String? _title = widget.title;

  String get topicId => widget.topicId;

  Future<Topic> _load() async {
    final topic = await context.read<ApiClient>().getTopic(topicId);
    if (mounted && _title != topic.title) setState(() => _title = topic.title);
    return topic;
  }

  Future<void> _toggleFavorite(BuildContext context) async {
    final session = context.read<Session>();
    final wasLoggedIn = session.isLoggedIn;
    if (!await ensureLoggedIn(context) || !context.mounted) return;
    // Quem acabou de entrar e já tinha este tópico nos favoritos queria
    // favoritar, não remover.
    if (!wasLoggedIn && session.isFavorite(topicId)) return;
    final messenger = ScaffoldMessenger.of(context);
    try {
      await session.toggleFavorite(topicId);
    } on ApiException catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.message)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    final isFavorite = session.isFavorite(topicId);
    final stage = session.progress?.stageFor(topicId);
    final locked = stage?.locked ?? false;

    return Scaffold(
      appBar: AppBar(
        title: Text(_title ?? ''),
        actions: [
          IconButton(
            tooltip: isFavorite ? 'Remover dos favoritos' : 'Favoritar',
            icon: Icon(isFavorite ? Icons.favorite : Icons.favorite_outline),
            onPressed: () => _toggleFavorite(context),
          ),
        ],
      ),
      body: AsyncLoader<Topic>(
        load: _load,
        builder: (context, topic) => _TopicBody(topic: topic),
      ),
      floatingActionButton: CooldownTicker(
        until: stage?.cooldownUntil,
        builder: (context, coolingDown) => FloatingActionButton.extended(
          onPressed: () => startLesson(context, topicId),
          icon: Icon(
            locked
                ? Icons.lock_open_rounded
                : (coolingDown
                      ? Icons.hourglass_top_rounded
                      : Icons.play_arrow_rounded),
          ),
          label: Text(
            locked
                ? 'Liberar fase'
                : (coolingDown ? 'Em espera' : 'Jogar fase'),
          ),
        ),
      ),
    );
  }
}

class _TopicBody extends StatelessWidget {
  const _TopicBody({required this.topic});

  final Topic topic;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return ListView(
      // Espaço extra no fim para o botão flutuante não cobrir a dica.
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
      children: [
        Text(topic.explanation, style: theme.textTheme.bodyLarge),
        const SizedBox(height: 16),
        for (final rule in topic.rules)
          Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    rule.form,
                    style: theme.textTheme.titleLarge?.copyWith(
                      color: colors.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(rule.usage, style: theme.textTheme.bodyMedium),
                  const SizedBox(height: 12),
                  Text('Exemplos', style: theme.textTheme.labelLarge),
                  const SizedBox(height: 4),
                  for (final example in rule.examples)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('•  '),
                          Expanded(
                            child: Text(
                              example,
                              style: theme.textTheme.bodyMedium?.copyWith(
                                fontStyle: FontStyle.italic,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        Card(
          elevation: 0,
          color: colors.tertiaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.lightbulb_outline,
                  color: colors.onTertiaryContainer,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    topic.tip,
                    style: theme.textTheme.bodyMedium?.copyWith(
                      color: colors.onTertiaryContainer,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
