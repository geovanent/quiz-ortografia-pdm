import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../models/topic.dart';
import '../services/api_client.dart';
import '../state/session.dart';
import '../widgets/async_loader.dart';
import '../widgets/login_required.dart';
import '../widgets/topic_tile.dart';

class FavoritesScreen extends StatelessWidget {
  const FavoritesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<Session>();
    if (!session.isLoggedIn) {
      return const LoginRequired(
        message: 'Entre para salvar e ver seus tópicos favoritos.',
      );
    }

    // A lista de tópicos é filtrada pelos favoritos da sessão, então a tela
    // reage na hora quando um tópico é favoritado ou removido.
    return AsyncLoader<List<TopicSummary>>(
      load: context.read<ApiClient>().getTopics,
      builder: (context, topics) {
        final favorites = topics
            .where((topic) => session.isFavorite(topic.id))
            .toList();
        if (favorites.isEmpty) {
          return const MessageView(
            icon: Icons.favorite_outline,
            message:
                'Você ainda não tem favoritos.\n'
                'Toque no coração de uma fase para guardá-la aqui.',
          );
        }
        return ListView(
          padding: const EdgeInsets.symmetric(vertical: 10),
          children: [for (final topic in favorites) TopicTile(topic: topic)],
        );
      },
    );
  }
}
